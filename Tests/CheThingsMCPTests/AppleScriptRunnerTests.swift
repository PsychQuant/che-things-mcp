import Foundation
import XCTest
@testable import CheThingsMCPCore

/// The executor every tool goes through. None of these tests needs Things 3:
/// the scripts below never address another application.
final class AppleScriptRunnerTests: XCTestCase {

    /// AppleScriptObjC lets the script report which thread `NSAppleScript` ran it on.
    private static let reportThread = """
    use framework "Foundation"
    use scripting additions
    return ((current application's NSThread's isMainThread()) as boolean) as text
    """

    // MARK: - Thread

    /// Apple documents NSAppleScript as main-thread only (Threading Programming Guide,
    /// Thread Safety Summary). On a background queue, Apple Events to Things stalled
    /// until the 120 s reply timeout (issue 5). Tool calls arrive on the cooperative
    /// pool, so the caller here is deliberately not the main thread.
    func testScriptsRunOnTheMainThreadWhenCalledFromABackgroundTask() async throws {
        let script = Self.reportThread
        let thread = try await Task.detached { try await AppleScriptRunner.run(script) }.value
        XCTAssertEqual(thread, "true", "NSAppleScript must run on the main thread")
    }

    // MARK: - Result

    func testReturnsTheStringTheScriptReturns() async throws {
        let output = try await AppleScriptRunner.run(#"return "id-1|||Name###""#)
        XCTAssertEqual(output, "id-1|||Name###")
    }

    func testAnEmptyResultIsAnEmptyString() async throws {
        let output = try await AppleScriptRunner.run(#"return """#)
        XCTAssertEqual(output, "")
    }

    // MARK: - Records (issue 23)

    /// A script that returns one tag record for each name. The names are given as code points, so no
    /// literal has to carry them, and no application is addressed.
    private static func tagsScript(_ names: [String]) -> String {
        let records = names.enumerated().map { index, name in
            let codePoints = name.unicodeScalars.map { String($0.value) }.joined(separator: ", ")
            return "{\"T\(index + 1)\", character id {\(codePoints)}, \"\"}"
        }
        return "return {\(records.joined(separator: ", "))}"
    }

    private func readTags(_ names: String...) async throws -> [Tag] {
        let script = Self.tagsScript(names)
        return try await ThingsManager(runScript: { _ in try await AppleScriptRunner.run(script) }, openURL: { _ in }).getTags()
    }

    // spectra-scenario: script-text / A text in Things 3 holds a separator / a name that would hide its record
    func testASeparatorInANameHidesNoRecord() async throws {
        for separator in ["\u{1F}", "\u{1E}"] {
            let tags = try await readTags("a\(separator)b", "second")
            XCTAssertEqual(tags.map(\.id), ["T1", "T2"])
            XCTAssertEqual(tags.map(\.name), ["a b", "second"])
        }
    }

    // spectra-scenario: script-text / A text in Things 3 holds a separator / a name that would forge a record
    func testSeparatorsInANameAddNoRecord() async throws {
        let tags = try await readTags("a\u{1F}\u{1E}T9\u{1F}forged\u{1F}")
        XCTAssertEqual(tags.map(\.id), ["T1"])
        XCTAssertEqual(tags.map(\.name), ["a  T9 forged "])
    }

    // spectra-scenario: script-text / A text in Things 3 holds a separator / a separator with a combining accent
    func testASeparatorThatACombiningCharacterFollowsIsReplacedToo() async throws {
        // AppleScript takes the two for one character, so its text item delimiters would not find the separator.
        for mark in ["\u{301}", "\u{FE0F}", "\u{200D}", "\u{20E3}", "\u{1F3FB}"] {
            let tags = try await readTags("a\u{1F}\(mark)b\u{1E}\(mark)c", "\(mark)d")
            XCTAssertEqual(tags.map { Array($0.name.unicodeScalars) },
                           [Array("a \(mark)b \(mark)c".unicodeScalars), Array("\(mark)d".unicodeScalars)])
        }
    }

    func testOtherTextInARecordIsReadAsItIs() async throws {
        for name in ["\u{FEFF}ab", "買牛奶 🥛", "line\r\nline\ttab", "a|||b###c, \"d\" \\"] {
            let tags = try await readTags(name)
            XCTAssertEqual(tags.first.map { Array($0.name.unicodeScalars) }, Array(name.unicodeScalars), name.debugDescription)
        }
    }

    // spectra-scenario: script-text / A record cannot be read / a value that is not text
    func testAValueThatIsNotTextFailsTheCall() async {
        for script in [#"return {{"T1", missing value, ""}}"#, #"return {{"T1", {"a"}, ""}}"#, #"return {{"T1", "a", ""}, "b"}"#,
                       #"return {"b", {"T1", "a", ""}}"#] {
            await assertThrows(script) { error in
                guard case .scriptError = error else { return XCTFail("got \(error)") }
            }
        }
    }

    func testNoRecordsIsAnEmptyString() async throws {
        let output = try await AppleScriptRunner.run("return {}")
        XCTAssertEqual(output, "")
    }

    // MARK: - Error mapping

    func testErrorMinus1743BecomesAutomationNotAuthorized() async {
        await assertThrows(#"error "Not authorized to send Apple events to Things3." number -1743"#) { error in
            guard case .automationNotAuthorized = error else { return XCTFail("got \(error)") }
        }
    }

    /// The error comes from AppleScript itself, in the language of this Mac: a message written by
    /// hand hid that the real one has a typographic apostrophe (issue 10).
    func testTheRealNotRunningErrorIsRecognised() async {
        await assertThrows("error number -600") { error in
            XCTAssertEqual(error, .thingsNotRunning)
        }
        await assertThrows("error number -600", installed: false) { error in
            XCTAssertEqual(error, .thingsNotInstalled)
        }
    }

    /// Without Things 3 its terminology is missing and the scripts do not compile. The
    /// application named here does not exist, so nothing is addressed.
    func testAScriptForAMissingApplicationBecomesThingsNotInstalled() async {
        let source = """
        tell application "No Such Application che-things-mcp"
            set status of to do id "x" to completed
        end tell
        """
        await assertThrows(source, installed: false) { error in
            XCTAssertEqual(error, .thingsNotInstalled)
        }
        await assertThrows(source, installed: true) { error in
            guard case .scriptError = error else { return XCTFail("got \(error)") }
        }
    }

    // spectra-scenario: script-turns / A started script gets no answer in time / an Apple Event that times out
    func testAnAppleEventWithoutAnAnswerHasAnUnknownResult() async {
        await assertThrows("error number -1712") { error in
            XCTAssertEqual(error, .resultUnknown)
        }
    }

    func testOtherErrorsKeepTheirMessage() async {
        await assertThrows(#"error "Can't make the list into a record." number -1700"#) { error in
            XCTAssertEqual(error, .scriptError("Can't make the list into a record."))
        }
    }

    private func assertThrows(_ source: String, installed: Bool = true, _ check: (ThingsError) -> Void,
                              file: StaticString = #filePath, line: UInt = #line) async {
        do {
            let output = try await AppleScriptRunner.run(source, isThingsInstalled: { installed })
            XCTFail("expected an error, got \(output)", file: file, line: line)
        } catch let error as ThingsError {
            check(error)
        } catch {
            XCTFail("expected a ThingsError, got \(error)", file: file, line: line)
        }
    }
}
