import Foundation
import XCTest

/// Issue 9: a structural guard for future tools. Every value interpolated into an AppleScript
/// string literal in `ThingsManager.swift` must go through one of the known-safe forms; a new
/// call site that interpolates a value raw fails here, whether or not a behaviour test lists it.
final class ScriptInterpolationGuardTests: XCTestCase {

    /// Interpolations of the form `\"\(…)` (inside an AppleScript string literal) whose content is
    /// not one of the safe forms. Safe: escaped text, a validated id, a built-in list id, formatter
    /// output (a date we produced), and ids inside user-facing error messages.
    static func unsafeInterpolations(in source: String) -> [String] {
        let pattern = #"\\"\\\(([^)]*\)?)\)"#
        let regex = try! NSRegularExpression(pattern: pattern)
        let safePrefixes = ["escapeForAppleScript(", "AppleScriptText.literal(", "formatter.string("]
        let safeExact: Set<String> = ["id", "listId"]
        var unsafe: [String] = []
        for line in source.components(separatedBy: "\n") {
            if line.contains("not found with ID") { continue }  // error message text, not script source
            let range = NSRange(line.startIndex..., in: line)
            for match in regex.matches(in: line, range: range) {
                guard let r = Range(match.range(at: 1), in: line) else { continue }
                let inner = String(line[r])
                if safeExact.contains(inner) || safePrefixes.contains(where: { inner.hasPrefix($0) }) { continue }
                unsafe.append(line.trimmingCharacters(in: .whitespaces))
            }
        }
        return unsafe
    }

    func testTheGuardFlagsARawInterpolation() {
        // The guard must catch what it exists to catch.
        let sample = #"""
            let script = "set name of t to \"\(name)\""
            let ok = "set name of t to \"\(escapeForAppleScript(name))\""
        """#
        XCTAssertEqual(Self.unsafeInterpolations(in: sample).count, 1)
    }

    func testThingsManagerHasNoRawInterpolation() throws {
        let source = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/CheThingsMCPCore/Things/ThingsManager.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        XCTAssertEqual(Self.unsafeInterpolations(in: text), [],
                       "a value is interpolated into AppleScript source without escaping or validation")
    }
}
