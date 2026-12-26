import Foundation
import CheMCPKit
import XCTest
@testable import CheThingsMCPCore

/// Stands in for the keychain item. No test reads or writes a real keychain, so how macOS answers
/// (its dialogs, its access lists) is not covered here.
final class FakeAuthTokenItem: AuthTokenItem, @unchecked Sendable {
    var stored: Data?
    /// When set, every call answers with it, as a keychain that is locked or refuses does.
    var failure: OSStatus?
    var failureAfterRemove: OSStatus?
    /// What another server stores between the read and the write of this one.
    var storedMeanwhile: Data?
    private(set) var calls: [String] = []

    init(_ token: String? = nil, failure: OSStatus? = nil) {
        stored = token.map { Data($0.utf8) }
        self.failure = failure
    }

    var token: String? { stored.map { String(decoding: $0, as: UTF8.self) } }

    func read() -> (OSStatus, Data?) {
        calls.append("read")
        defer { if let storedMeanwhile { stored = storedMeanwhile } }
        if let failure { return (failure, nil) }
        return stored.map { (errSecSuccess, $0) } ?? (errSecItemNotFound, nil)
    }

    func add(_ token: Data) -> OSStatus {
        calls.append("add")
        if let failure { return failure }
        if stored != nil { return errSecDuplicateItem }
        stored = token
        return errSecSuccess
    }

    func remove() -> OSStatus {
        calls.append("remove")
        if let failure { return failure }
        if stored == nil { return errSecItemNotFound }
        stored = nil
        failure = failureAfterRemove
        return errSecSuccess
    }
}

extension ThingsManager {
    /// The manager of the tests that are not about the auth token.
    init(runScript: @escaping @Sendable (String) async throws -> String,
         openURL: @escaping @Sendable (URL) -> Void, token: String? = nil,
         isThingsInstalled: @escaping @Sendable () -> Bool = { true }) {
        self.init(runScript: runScript, openURL: openURL,
                  authTokens: AuthTokens(environment: [:], item: FakeAuthTokenItem(token)),
                  isThingsInstalled: isThingsInstalled)
    }
}

final class AuthTokenTests: XCTestCase {

    private static let id = "57BMhr9XYnzqypyo1uWFfY"
    private static let checklist = #"{"id": "\#(id)", "items": ["a"]}"#

    private final class URLs: @unchecked Sendable { var all: [String] = [] }

    /// Calls `tool` as a client does. The answer, whether it is an error, and the URLs that were opened.
    private func call(_ tool: String, _ json: String = "{}", environment: String? = nil,
                      with item: FakeAuthTokenItem) async throws -> (text: String, isError: Bool, urls: [String]) {
        let urls = URLs()
        let tokens = AuthTokens(environment: environment.map { ["THINGS3_AUTH_TOKEN": $0] } ?? [:], item: item)
        let manager = ThingsManager(runScript: { _ in "" }, openURL: { urls.all.append($0.absoluteString) }, authTokens: tokens)
        let server = try await CheThingsMCPServer(thingsManager: manager)
        let arguments = try JSONDecoder().decode([String: Value].self, from: Data(json.utf8))
        let result = await server.executeToolCall(.init(name: tool, arguments: arguments))
        guard case .text(let text, _, _)? = result.content.first else { throw ThingsError.notFound("text reply") }
        return (text, result.isError ?? false, urls.all)
    }

    // MARK: - Where the token comes from

    // spectra-scenario: auth-token / The server needs the token / the sources in their order
    func testTheSourcesInTheirOrder() async throws {
        for (environment, stored, used, source) in [
            ("tok-E", "tok-K", "tok-E", "environment"), ("tok-E", nil, "tok-E", "environment"),
            (nil, "tok-K", "tok-K", "keychain"), ("", "tok-K", "tok-K", "keychain"), (nil, nil, nil, "none"),
        ] as [(String?, String?, String?, String)] {
            for tool in ["add_checklist_items", "set_checklist_items"] {
                let reply = try await call(tool, Self.checklist, environment: environment, with: FakeAuthTokenItem(stored))
                XCTAssertFalse(reply.isError, reply.text)
                let url = try XCTUnwrap(reply.urls.first)
                if let used { XCTAssertTrue(url.hasSuffix("&auth-token=\(used)"), url) } else { XCTAssertFalse(url.contains("auth-token"), url) }
            }
            let status = try await call("check_auth_status", environment: environment, with: FakeAuthTokenItem(stored))
            let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(status.text.utf8)) as? [String: Any], status.text)
            XCTAssertEqual(parsed["source"] as? String, source)
            XCTAssertEqual(parsed["configured"] as? Bool, used != nil)
            XCTAssertEqual((parsed["message"] as? String)?.contains("--store-auth-token"), source != "environment", status.text)
            for value in [environment, stored] { if let value, !value.isEmpty { XCTAssertFalse(status.text.contains(value), status.text) } }
        }
    }

    // spectra-scenario: auth-token / The server needs the token / the keychain is not read before it is needed
    func testTheKeychainIsReadOnlyWhenItIsNeeded() async throws {
        let item = FakeAuthTokenItem("key")
        _ = try await call("get_areas", with: item)
        _ = try await call("add_checklist_items", Self.checklist, environment: "env", with: item)
        XCTAssertEqual(item.calls, [])
        _ = try await call("add_checklist_items", Self.checklist, with: item)
        XCTAssertEqual(item.calls, ["read"])
    }

    // spectra-scenario: auth-token / The server needs the token / a keychain that cannot be read
    func testAKeychainThatCannotBeRead() async throws {
        let item = FakeAuthTokenItem("key", failure: errSecInteractionNotAllowed)
        for tool in ["add_checklist_items", "set_checklist_items"] {
            let reply = try await call(tool, Self.checklist, with: item)
            XCTAssertTrue(reply.isError, reply.text)
            XCTAssertTrue(reply.text.contains("could not be read") && reply.text.contains("(-25308)"), reply.text)
            XCTAssertEqual(reply.urls, [])
        }
        let status = try await call("check_auth_status", with: item)
        let parsed = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(status.text.utf8)) as? [String: Any], status.text)
        XCTAssertEqual(parsed["source"] as? String, "unknown")
        XCTAssertEqual(parsed["configured"] as? Bool, false)
        XCTAssertTrue((parsed["message"] as? String)?.contains("(-25308)") ?? false, status.text)
    }

    func testAnItemWithoutReadableTextIsAnError() throws {
        for data in [Data(), Data([0xFF, 0xFE])] {
            let item = FakeAuthTokenItem()
            item.stored = data
            XCTAssertThrowsError(try AuthTokens(environment: [:], item: item).current())
        }
    }

    // MARK: - set_auth_token

    // spectra-scenario: auth-token / A client sets the token / the first token
    func testTheFirstTokenIsStored() async throws {
        let item = FakeAuthTokenItem()
        let reply = try await call("set_auth_token", #"{"token": " new\n"}"#, with: item)
        XCTAssertFalse(reply.isError, reply.text)
        XCTAssertEqual(item.token, "new")
        XCTAssertFalse(reply.text.contains("new"), reply.text)
        let later = try await call("add_checklist_items", Self.checklist, with: item)
        XCTAssertTrue(try XCTUnwrap(later.urls.first).hasSuffix("&auth-token=new"))
    }

    // spectra-scenario: auth-token / A client sets the token / there is a token already
    func testATokenIsNeverReplacedByTheTool() async throws {
        for (environment, stored, way) in [
            ("env", nil, "restart the server"), ("env", "key", "restart the server"), (nil, "key", "--store-auth-token"),
        ] as [(String?, String?, String)] {
            for text in ["new", "two words", ""] {
                let item = FakeAuthTokenItem(stored)
                let reply = try await call("set_auth_token", #"{"token": "\#(text)"}"#, environment: environment, with: item)
                XCTAssertTrue(reply.isError, reply.text)
                XCTAssertTrue(reply.text.contains("does not replace a token") && reply.text.contains(way), reply.text)
                XCTAssertEqual(item.token, stored)
                XCTAssertFalse(item.calls.contains("add") || item.calls.contains("remove"), "\(item.calls)")
            }
        }
    }

    // spectra-scenario: auth-token / A client sets the token / another server stores one at the same time
    func testATokenThatAnotherServerStoresMeanwhileStays() async throws {
        let item = FakeAuthTokenItem()
        item.storedMeanwhile = Data("other".utf8)
        let reply = try await call("set_auth_token", #"{"token": "new"}"#, with: item)
        XCTAssertTrue(reply.isError && reply.text.contains("does not replace a token"), reply.text)
        XCTAssertEqual(item.token, "other")
    }

    // spectra-scenario: auth-token / A client sets the token / the keychain cannot be read
    func testNothingIsStoredWhenTheKeychainCannotBeRead() async throws {
        let item = FakeAuthTokenItem(failure: errSecAuthFailed)
        let reply = try await call("set_auth_token", #"{"token": "new"}"#, with: item)
        XCTAssertTrue(reply.isError && reply.text.contains("could not be read"), reply.text)
        XCTAssertEqual(item.calls, ["read"])
    }

    // spectra-scenario: auth-token / A client sets the token / a text that is not a token
    func testATextThatIsNotATokenIsRefused() async throws {
        for text in [#""#, #"  "#, #"two words"#, #"a\nb"#, #"a\u0000b"#] {
            let item = FakeAuthTokenItem()
            let reply = try await call("set_auth_token", #"{"token": "\#(text)"}"#, with: item)
            XCTAssertTrue(reply.isError && reply.text.contains("not an auth token"), "\(text): \(reply.text)")
            XCTAssertNil(item.token)
        }
    }

    // MARK: - --store-auth-token

    private func store(_ input: String?, _ item: FakeAuthTokenItem) -> (code: Int32, text: String) {
        StoreAuthTokenCommand.result(arguments: ["--store-auth-token"], input: { input.map { Data($0.utf8) } },
                                     tokens: AuthTokens(environment: [:], item: item))
    }

    // spectra-scenario: auth-token / The user stores the token / with and without an older token
    func testTheUserStoresOrReplacesTheToken() {
        for old in [nil, "old"] as [String?] {
            let item = FakeAuthTokenItem(old)
            let result = store("new-token\n", item)
            XCTAssertEqual(result.code, 0, result.text)
            XCTAssertEqual(item.token, "new-token")
            XCTAssertFalse(result.text.contains("new-token"), result.text)
        }
    }

    // spectra-scenario: auth-token / The user stores the token / input that cannot be used
    func testTheCommandStoresNothingFromInputThatCannotBeUsed() {
        for input in [nil, "", "two words"] as [String?] {
            let item = FakeAuthTokenItem("old")
            let result = store(input, item)
            XCTAssertEqual(result.code, 1, result.text)
            XCTAssertEqual(item.token, "old")
            XCTAssertFalse(result.text.contains("two words"), result.text)
        }
        let locked = FakeAuthTokenItem("old", failure: errSecAuthFailed)
        XCTAssertEqual(store("new", locked).code, 1)
        XCTAssertEqual(locked.token, "old")
        let half = FakeAuthTokenItem("old")
        half.failureAfterRemove = errSecAuthFailed
        let result = store("new", half)
        XCTAssertTrue(result.code == 1 && result.text.contains("the older one is removed"), result.text)
    }

    // spectra-scenario: auth-token / The user stores the token / other text on the command line
    func testTheCommandRefusesOtherTextOnTheCommandLine() {
        for arguments in [["--store-auth-token", "abc123"], ["abc123", "--store-auth-token"], ["--store-auth-token", ""],
                          ["--store-auth-token=abc123"], ["--store-auth-token", "--store-auth-token"]] {
            XCTAssertTrue(StoreAuthTokenCommand.isRequested(arguments), "\(arguments)")
            let item = FakeAuthTokenItem("old")
            var asked = false
            let result = StoreAuthTokenCommand.result(arguments: arguments, input: { asked = true; return Data("new".utf8) },
                                                      tokens: AuthTokens(environment: [:], item: item))
            XCTAssertEqual(result.code, 1, "\(arguments)")
            XCTAssertFalse(asked, "\(arguments)")
            XCTAssertEqual(item.token, "old")
            XCTAssertEqual(item.calls, [], "\(arguments)")
            XCTAssertTrue(result.text.contains("asks for the token itself"), result.text)
            XCTAssertFalse(result.text.contains("abc123"), result.text)
        }
        XCTAssertFalse(StoreAuthTokenCommand.isRequested([]))
        XCTAssertFalse(StoreAuthTokenCommand.isRequested(["abc123"]))
    }
}
