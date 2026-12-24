import Foundation
import XCTest

/// Issue 9: a structural guard for future tools. Every value interpolated into an AppleScript
/// string literal in the files that generate scripts must go through one of the known-safe forms; a new
/// call site that interpolates a value raw fails here, whether or not a behaviour test lists it.
final class ScriptInterpolationGuardTests: XCTestCase {

    /// Interpolations of the form `\"\(…)` (inside an AppleScript string literal) whose content is
    /// not one of the safe forms. Safe: escaped text, a validated id, a built-in list id, and
    /// ids inside user-facing error messages.
    static func unsafeInterpolations(in source: String) -> [String] {
        let pattern = #"\\"\\\(([^)]*\)?)\)"#
        let regex = try! NSRegularExpression(pattern: pattern)
        let safePrefixes = ["escapeForAppleScript(", "AppleScriptText.literal("]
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

    private func scriptSources() throws -> [(name: String, text: String)] {
        let folder = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Sources/CheThingsMCPCore/Things")
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" }
        return try files.map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
    }

    func testNoScriptSourceHasARawInterpolation() throws {
        let sources = try scriptSources()
        XCTAssertTrue(sources.contains { $0.name == "ThingsManager.swift" })
        for (name, text) in sources {
            XCTAssertEqual(Self.unsafeInterpolations(in: text), [],
                           "\(name): a value is interpolated into AppleScript source without escaping or validation")
        }
    }

    /// Issue 7: AppleScript reads date text by region. Outside comments no source may write it.
    func testNoScriptSourceWritesDateText() throws {
        for (name, text) in try scriptSources() {
            for line in text.components(separatedBy: "\n") where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                XCTAssertNil(line.range(of: #"\bdate (\\?"|\\\()"#, options: .regularExpression), "\(name): \(line)")
            }
        }
    }
}
