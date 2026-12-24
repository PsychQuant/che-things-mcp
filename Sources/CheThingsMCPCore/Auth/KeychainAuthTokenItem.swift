import Foundation
import Security

/// The one keychain item that holds the auth token, as the calls and status codes of the Security
/// framework. Replaced in tests, so that no test reads or writes a real keychain.
protocol AuthTokenItem: Sendable {
    func read() -> (OSStatus, Data?)
    /// `errSecDuplicateItem` when there is an item; it stays as it is.
    func add(_ token: Data) -> OSStatus
    /// `errSecItemNotFound` when there is no item.
    func remove() -> OSStatus
}

struct KeychainAuthTokenItem: AuthTokenItem {

    static let service = "com.checheng.CheThingsMCP"
    static let account = AuthTokens.variable

    /// Whether macOS may ask the user something. The server must not wait for an answer that nobody
    /// may be there to give.
    let dialogs: Bool

    /// The file-based keychain, because the data protection keychain is for programs with a
    /// provisioning profile, which a command-line tool cannot carry (Apple TN3137).
    private var query: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: Self.service,
            kSecAttrAccount: Self.account,
            kSecUseDataProtectionKeychain: false,
        ]
    }

    func read() -> (OSStatus, Data?) {
        prepare()
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &result)
        return (status, result as? Data)
    }

    func add(_ token: Data) -> OSStatus {
        prepare()
        let attributes: [CFString: Any] = [kSecValueData: token, kSecAttrLabel: "Things 3 auth token (che-things-mcp)"]
        return SecItemAdd(query.merging(attributes) { $1 } as CFDictionary, nil)
    }

    func remove() -> OSStatus {
        prepare()
        return SecItemDelete(query as CFDictionary)
    }

    /// Deprecated, but the switch that the file-based keychain has for this. In Apple's published source
    /// (Security-61901.120.67) that keychain does not look at `kSecUseAuthenticationContext`.
    private func prepare() {
        if !dialogs { SecKeychainSetUserInteractionAllowed(false) }
    }
}
