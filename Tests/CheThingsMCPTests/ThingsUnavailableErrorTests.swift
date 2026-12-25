import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 10: whether Things 3 is missing or not running is decided by the error number, not by
/// the language of the message.
final class ThingsUnavailableErrorTests: XCTestCase {

    private func map(_ number: Int?, _ message: String, installed: Bool) -> ThingsError? {
        ThingsError.unavailableError(errorNumber: number, message: message, isInstalled: { installed })
    }

    // spectra-scenario: things-unavailable-errors / The message is in another language / numbers with a localized message
    func testTheNumberDecidesWhateverTheLanguage() {
        let cases: [(number: Int, installed: Bool, expected: ThingsError?)] = [
            (-600, true, .thingsNotRunning),
            (-600, false, .thingsNotInstalled),
            (-1728, false, .thingsNotInstalled),
            (-2740, false, .thingsNotInstalled),
            (-2741, false, .thingsNotInstalled),
            (-10814, false, .thingsNotInstalled),
            (-1728, true, nil),
            (-2740, true, nil),
            (-2741, true, nil),
            (-10814, true, nil),
            (-1700, false, nil),
        ]
        let messages = ["無法取得「application \"Things3\"」。", "Das Programm wurde nicht gefunden.",
                        "Can’t get application \"Things3\"."]
        for (number, installed, expected) in cases {
            for message in messages {
                XCTAssertEqual(map(number, message, installed: installed), expected,
                               "\(number), installed: \(installed), \(message)")
            }
        }
    }

    // spectra-scenario: things-unavailable-errors / A script error quotes the English text / a project with that name
    func testAnErrorThatQuotesTheEnglishTextStaysAScriptError() {
        XCTAssertNil(map(-1728, "Can't get project \"Application isn't running\".", installed: true))
        XCTAssertNil(map(-1700, "Can't get application", installed: false))
    }

    // spectra-scenario: things-unavailable-errors / The error has no number / both apostrophes
    func testWithoutANumberTheEnglishTextIsReadWithEitherApostrophe() {
        for apostrophe in ["'", "\u{2019}"] {
            XCTAssertEqual(map(nil, "Application isn\(apostrophe)t running.", installed: true), .thingsNotRunning)
            XCTAssertEqual(map(nil, "Can\(apostrophe)t get application \"Things3\".", installed: false), .thingsNotInstalled)
        }
        XCTAssertNil(map(nil, "Can't get application \"Things3\".", installed: true))
        XCTAssertNil(map(nil, "Unknown error", installed: false))
    }

    // spectra-scenario: things-unavailable-errors / Things 3 is installed but not running / the text for a stopped application
    func testTheNotRunningTextDoesNotSayNotInstalled() {
        let text = ThingsError.thingsNotRunning.localizedDescription
        XCTAssertTrue(text.contains("Open Things 3"))
        XCTAssertFalse(text.contains("not installed"))
    }

    // spectra-scenario: things-unavailable-errors / The question fails / counts and error numbers
    /// Runs the script that looks for a project, with a number or an error in place of the question
    /// to Things 3 and without the application.
    func testOnlyNoProjectAndMinus1728AreReportedAsNotFound() async {
        final class Recorder: @unchecked Sendable { var created = false }
        func nothingCreated(_ cause: ThingsError) -> ThingsError { .creationFailed(.nothing, cause: cause) }
        let notFound = nothingCreated(.invalidParameter("Project 'Work' not found"))
        let cases: [(answer: String, expected: ThingsError?, installed: Bool)] = [
            ("return 0", notFound, true),
            ("return 1", nil, true),
            ("return 2", nil, true),
            (#"error "x" number -1728"#, notFound, true),
            (#"error "x" number -1728"#, nothingCreated(.thingsNotInstalled), false),
            (#"error "x" number -600"#, nothingCreated(.thingsNotRunning), true),
            (#"error "x" number -1743"#, nothingCreated(.automationNotAuthorized(binaryPath: AutomationSetup.currentBinaryPath())), true),
            (#"error "x" number -1712"#, .notStarted, true),
        ]
        for (answer, expected, installed) in cases {
            let recorder = Recorder()
            let manager = ThingsManager(runScript: { script in
                guard script.contains("whose name is \"Work\"") else { recorder.created = true; return "id" }
                let local = script
                    .replacingOccurrences(of: #"tell application "Things3""#, with: "tell me")
                    .replacingOccurrences(of: #"count of (projects whose name is "Work")"#, with: "my question()")
                guard !local.contains("Things3"), !local.contains("projects") else {
                    throw ThingsError.scriptError("not run, it would address Things 3: \(local)")
                }
                return try await AppleScriptRunner.run("on question()\n\(answer)\nend question\n\(local)",
                                                       isThingsInstalled: { installed })
            }, openURL: { _ in }, isThingsInstalled: { installed })
            var error: ThingsError?
            do { _ = try await manager.addTodo(name: "n", projectName: "Work") } catch let e as ThingsError { error = e } catch { XCTFail("\(error)") }
            XCTAssertEqual(error, expected, answer)
            XCTAssertEqual(recorder.created, expected == nil, answer)
        }
    }

    func testTheInstallLookupFindsNoMadeUpApplication() {
        XCTAssertFalse(AutomationProbe.isInstalled(bundleID: "com.example.che-things-mcp.no-such-app"))
    }

    /// Pins the names used in the mapping to the numbers the comments give.
    func testSDKConstantsMatchTheDocumentedValues() {
        XCTAssertEqual(Int(procNotFound), -600)
        XCTAssertEqual(Int(errAENoSuchObject), -1728)
        XCTAssertEqual(Int(kLSApplicationNotFoundErr), -10814)
    }
}
