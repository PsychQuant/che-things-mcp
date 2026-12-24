import Foundation

/// The auth token of Things 3: where it comes from and who may change it (issues 18 and 15).
///
/// The environment variable goes first, then the keychain. Nothing is kept in memory, so a token
/// that the user stores with `--store-auth-token` counts from the next call.
public struct AuthTokens: Sendable {

    public enum Source: String, Sendable {
        case environment
        case keychain
    }

    static let variable = "THINGS3_AUTH_TOKEN"

    private let environmentToken: String?
    private let item: any AuthTokenItem

    init(environment: [String: String], item: any AuthTokenItem) {
        environmentToken = environment[Self.variable].flatMap { $0.isEmpty ? nil : $0 }
        self.item = item
    }

    /// The token and its source, or nil when there is none. The keychain is read only when the
    /// environment has no token. Throws when the keychain does not say whether there is one.
    func current() throws -> (token: String, source: Source)? {
        if let environmentToken { return (environmentToken, .environment) }
        let (status, data) = item.read()
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw AuthTokenError.keychain("read", status) }
        guard let data, let token = String(data: data, encoding: .utf8), !token.isEmpty else {
            throw AuthTokenError.keychain("read", errSecDecode)
        }
        return (token, .keychain)
    }

    /// For the tool `set_auth_token`: stores the token only when there is none from any source.
    func setFirst(_ text: String) throws {
        let token = try Self.validated(text)
        if let source = try current()?.source { throw AuthTokenError.alreadySet(source) }
        // Another server may have stored one since: the keychain itself refuses a second item.
        let status = item.add(Data(token.utf8))
        if status == errSecDuplicateItem { throw AuthTokenError.alreadySet(.keychain) }
        guard status == errSecSuccess else { throw AuthTokenError.keychain("stored", status) }
    }

    /// For the user's own command `--store-auth-token`: stores the token in place of the one that is there.
    /// Removes and adds instead of updating: macOS lets the program that adds an item read it, and an
    /// update would leave an item that another copy of this program added as unreadable as it was.
    func replace(_ text: String) throws {
        let token = Data(try Self.validated(text).utf8)
        let removed = item.remove()
        guard removed == errSecSuccess || removed == errSecItemNotFound else {
            throw AuthTokenError.keychain("replaced", removed)
        }
        let added = item.add(token)
        guard added == errSecSuccess else {
            throw AuthTokenError.keychain(removed == errSecSuccess ? "stored, and the older one is removed" : "stored", added)
        }
    }

    /// The text without the white space around it. A text with white space or a control character
    /// inside is not a token, and is most likely something else from the clipboard.
    private static func validated(_ text: String) throws -> String {
        let token = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let refused = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)
        guard !token.isEmpty, token.rangeOfCharacter(from: refused) == nil else { throw AuthTokenError.notAToken }
        return token
    }

    /// The command with which the user stores or replaces the token.
    static var storeCommand: String {
        "pbpaste | \(ThingsError.shellQuoted(AutomationSetup.currentBinaryPath())) --store-auth-token"
    }
}

enum AuthTokenError: LocalizedError, Equatable {
    case alreadySet(AuthTokens.Source)
    case notAToken
    case keychain(_ action: String, OSStatus)

    var errorDescription: String? {
        switch self {
        case .alreadySet(.environment):
            return """
            An auth token is already set, by the environment variable \(AuthTokens.variable), and \
            set_auth_token does not replace a token. Nothing was changed. Only the user can change it: \
            edit or remove the variable where this server is configured, then restart the server.
            """
        case .alreadySet(.keychain):
            return """
            An auth token is already stored in the keychain, and set_auth_token does not replace a token. \
            Nothing was changed. Only the user can replace it: copy the new token in Things 3, then run \
            this in a terminal: \(AuthTokens.storeCommand)
            """
        case .notAToken:
            return """
            This is not an auth token: it is empty, or it has a space or a line break inside. \
            Nothing was stored. Copy the token in Things 3 > Settings > General > Enable Things URLs > Manage.
            """
        case .keychain(let action, let status):
            let reason = SecCopyErrorMessageString(status, nil) as String? ?? "unknown error"
            return """
            The auth token in the keychain could not be \(action): \(reason) (\(status)). \
            The user can store the token with this command in a terminal: \(AuthTokens.storeCommand) \
            or set the environment variable \(AuthTokens.variable) where this server is configured.
            """
        }
    }
}

/// `CheThingsMCP --store-auth-token`: the user stores the token without showing it to a model.
public enum StoreAuthTokenCommand {

    /// Reads the token from standard input. Returns the exit code of the process.
    public static func run() -> Int32 {
        let input = isatty(STDIN_FILENO) == 1 ? nil : FileHandle.standardInput.readDataToEndOfFile()
        let (code, text) = result(input: input, tokens: AuthTokens(environment: [:], item: KeychainAuthTokenItem(dialogs: true)))
        fputs(text + "\n", code == 0 ? stdout : stderr)
        return code
    }

    /// `input` is nil when standard input is a terminal: what is typed there would stay on the screen.
    static func result(input: Data?, tokens: AuthTokens) -> (code: Int32, text: String) {
        guard let input else {
            return (2, "Copy the token in Things 3, then pipe it in: \(AuthTokens.storeCommand)")
        }
        do {
            try tokens.replace(String(data: input, encoding: .utf8) ?? "")
            return (0, """
            The auth token is stored in the keychain (service \(KeychainAuthTokenItem.service), \
            account \(KeychainAuthTokenItem.account)).
            The server uses it from the next checklist call, without a restart. If \(AuthTokens.variable) \
            is set where the server is configured, that value still goes first.
            """)
        } catch {
            return (1, error.localizedDescription)
        }
    }
}
