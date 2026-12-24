import XCTest
@testable import CheThingsMCPCore

/// Issue 9: values that enter AppleScript source must be escaped or validated.
final class AppleScriptTextTests: XCTestCase {

    func testEscapeHandlesBackslashBeforeQuote() {
        // Backslash first, or the backslash added for a quote would itself be doubled.
        XCTAssertEqual(AppleScriptText.escape(#"a"b\c"#), #"a\"b\\c"#)
    }

    // spectra-scenario: script-text / Text with characters that AppleScript reads / a combining character after a quote
    func testEscapeSeesACharacterThatACombiningOneFollows() {
        // `"` followed by U+0301 is one Swift character, but AppleScript reads the quote.
        for mark in ["\u{301}", "\u{FE0F}", "\u{200D}", "\u{20E3}", "\u{1F3FB}"] {
            XCTAssertEqual(Array(AppleScriptText.escape("a\"\(mark)b\\\(mark)c").unicodeScalars),
                           Array("a\\\"\(mark)b\\\\\(mark)c".unicodeScalars))
            XCTAssertEqual(Array(AppleScriptText.escape("a\u{1F}\(mark)b\u{1E}\(mark)c").unicodeScalars),
                           Array("a \(mark)b \(mark)c".unicodeScalars))
        }
    }

    // spectra-scenario: script-text / The first character of a text is U+FEFF / at the start and in the middle
    /// AppleScript returns the code points it read, one record each. The script addresses no application.
    func testAppleScriptLeavesOutAByteOrderMarkAtTheStart() async throws {
        for (text, codePoints) in [("\u{FEFF}ab", ["97", "98"]), ("a\u{FEFF}b", ["97", "65279", "98"])] {
            let output = try await AppleScriptRunner.run("""
            set output to {}
            repeat with codePoint in (id of \(AppleScriptText.literal(text)))
                set end of output to {(contents of codePoint) as text}
            end repeat
            return output
            """)
            XCTAssertEqual(output, codePoints.map { $0 + AppleScriptText.recordSeparator }.joined(), text.debugDescription)
        }
    }

    func testLiteralIsQuotedAndEscaped() {
        XCTAssertEqual(AppleScriptText.literal(#"say "hi""#), #""say \"hi\"""#)
        XCTAssertEqual(AppleScriptText.literal(""), #""""#)
    }

    func testValidatedIDAcceptsThingsIDForms() throws {
        // Observed form (22 alphanumerics) and UUID-style ids from older data.
        XCTAssertEqual(try AppleScriptText.validatedID("57BMhr9XYnzqypyo1uWFfY"), "57BMhr9XYnzqypyo1uWFfY")
        XCTAssertEqual(try AppleScriptText.validatedID("5A1C3B2D-0E4F-4A6B-9C8D-112233445566"),
                       "5A1C3B2D-0E4F-4A6B-9C8D-112233445566")
    }

    func testValidatedIDRejectsAnythingThatCouldLeaveTheLiteral() {
        let rejected = ["", "a\"b", "a\\b", "a b", "a&b", "a\nb", "a'b", String(repeating: "a", count: 65), "é"]
        for value in rejected {
            XCTAssertThrowsError(try AppleScriptText.validatedID(value), "accepted \(value.debugDescription)") { error in
                guard case ThingsError.invalidParameter = error else {
                    return XCTFail("expected invalidParameter for \(value.debugDescription), got \(error)")
                }
            }
        }
    }

    func testValidatedIDErrorDoesNotEchoTheValue() {
        // The rejected value is caller-controlled; the message names the rule, not the input.
        XCTAssertThrowsError(try AppleScriptText.validatedID("x\" & do something")) { error in
            XCTAssertFalse(error.localizedDescription.contains("do something"))
        }
    }

    func testLiteralNeverCarriesTheOutputSeparators() {
        // Text this server writes must not be able to split a field or record when it is read back.
        let value = "a\u{1F}b\u{1E}c"
        let literal = AppleScriptText.literal(value)
        XCTAssertFalse(literal.contains(AppleScriptText.fieldSeparator))
        XCTAssertFalse(literal.contains(AppleScriptText.recordSeparator))
        XCTAssertEqual(literal, #""a b c""#)
    }

    func testSeparatorsAreControlCharacters() {
        XCTAssertEqual(AppleScriptText.fieldSeparator, "\u{1F}")
        XCTAssertEqual(AppleScriptText.recordSeparator, "\u{1E}")
    }
}
