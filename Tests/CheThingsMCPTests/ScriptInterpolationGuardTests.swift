import Foundation
import XCTest

/// Issue 9: a structural guard for future tools. Every value written into a string in the files
/// that generate scripts has to be on the list below; a new call site that writes a value raw
/// fails here, whether or not a behaviour test lists it. What the listed names hold is checked by
/// `ScriptLiteralTests` and `IDValidationTests`.
final class ScriptInterpolationGuardTests: XCTestCase {

    /// Escaped by the call itself.
    private static let escapingCalls = ["escapeForAppleScript(", "AppleScriptText.literal(", "getListReference("]
    /// Built in this code from script text, constants, numbers and escaped values.
    private static let builtHere: Set<String> = [
        "AppleScriptText.fieldSeparatorExpression", "AppleScriptText.recordSeparatorExpression",
        "listId", "listRef", "projectRef", "areaRef", "collection", "containerReads", "target", "keep",
        "properties", #"properties.joined(separator: ", ")"#, #"updates.joined(separator: "\n            ")"#,
        #"postCreateStatements.joined(separator: "\n            ")"#, "moveCommand", "showCommand", "status", "varName",
        #"schedule?.setup ?? """#, #"due?.setup ?? """#, "variable", "year", "month", "day",
        "encodedItems", "encodedToken",
    ]
    /// Allowed only in a function that has replaced the argument by its validated form.
    private static let ids: Set<String> = ["id", "todoId"]

    /// The values written into strings that are not on the list: `\(value)` in any kind of string
    /// literal, and `+` between a string literal and a value.
    static func unsafeInterpolations(in source: String) -> [String] {
        // Error texts are read by people, not by AppleScript.
        let code = source.components(separatedBy: "public actor ThingsManager").last!
            .components(separatedBy: "\n")
            .filter { !$0.contains("ThingsError.") && !$0.contains("\\(parameter) '") && !$0.trimmingCharacters(in: .whitespaces).hasPrefix("//") }
        var unsafe: [String] = []
        var validated: Set<String> = []
        for line in code {
            if line.contains(#/\bfunc /#) { validated = [] }
            if let m = line.firstMatch(of: #/let (\w+) = try (?:\w+\.map\()?AppleScriptText\.validatedID[()]/#) { validated.insert(String(m.1)) }
            for value in interpolations(in: line) {
                let allowed = builtHere.contains(value) || (ids.contains(value) && validated.contains(value))
                    || escapingCalls.contains { value.hasPrefix($0) && value.hasSuffix(")") }
                    || (value == "$0" && line.contains("areaRef.map"))
                if !allowed { unsafe.append(line.trimmingCharacters(in: .whitespaces)) }
            }
            let joined = line.replacing(#"+ "\n""#, with: "")
            if joined.contains(#/"\s*\+\s*[A-Za-z_(]|[\w)\]]\s*\+\s*"/#) { unsafe.append(line.trimmingCharacters(in: .whitespaces)) }
        }
        return unsafe
    }

    private static func interpolations(in line: String) -> [String] {
        line.ranges(of: #/\\#*\(/#).map { start in
            var depth = 1
            return String(line[start.upperBound...].prefix { character in
                if character == "(" { depth += 1 }
                if character == ")" { depth -= 1 }
                return depth > 0
            })
        }
    }

    func testTheGuardFlagsEveryWayToWriteARawValue() {
        // The guard must catch what it exists to catch.
        let raw = [
            #"let script = "set name of t to \"\(name)\"""#,
            #"let script = "set name of t to \"Re: \(name)\"""#,
            #"    move to do id "\(name)""#,
            #"    set due of t to \(raw)"#,
            ##"let script = #"set name of t to "\#(name)""#"##,
            #"let script = "set name of t to \"" + name + "\"""#,
            #"    delete to do id "\(id)""#,
            "func a() {\n    let id = try AppleScriptText.validatedID(id)\n}\nfunc b() {\n    delete to do id \"\\(id)\"\n}",
        ]
        for line in raw { XCTAssertEqual(Self.unsafeInterpolations(in: line).count, 1, line) }
        let safe = [
            #"let ok = "set name of t to \"\(escapeForAppleScript(name))\"""#,
            "    let id = try AppleScriptText.validatedID(id)\n    delete to do id \"\\(id)\"",
        ]
        for line in safe { XCTAssertEqual(Self.unsafeInterpolations(in: line), [], line) }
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
        for (name, text) in sources where name != "AppleScriptText.swift" {  // the escaping itself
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
