import Foundation
import XCTest

/// Issue 9: a structural guard for future tools. It reads the files that generate scripts line by
/// line. A value written into a string, joined to one, or added to a variable that holds part of a
/// script has to be on a list below, so the usual
/// ways to write a raw value into a script fail here without a test for the tool. It goes by the
/// spelling: what a listed name holds, and text that is built another way (`String(format:)`, a sum
/// of variables only), it does not see. Those are the work of `ScriptLiteralTests` and
/// `IDValidationTests`, which look at the scripts themselves.
final class ScriptInterpolationGuardTests: XCTestCase {

    /// Escaped by the call itself.
    private static let escapingCalls = ["escapeForAppleScript(", "AppleScriptText.literal(", "getListReference("]
    /// Built in this code from script text, constants, numbers and escaped values.
    private static let builtHere: Set<String> = [
        "listId", "listRef", "projectRef", "areaRef", "collection", "containerReads", "target", "keep",
        "properties", #"properties.joined(separator: ", ")"#, "reference", "lookup",
        #"statements.joined(separator: "\n        ")"#, "newItem", "makeCommand", "setup", "question", "moveCommand", "showCommand", "status", "varName",
        #"schedule?.setup ?? """#, #"due?.setup ?? """#, "variable", "year", "month", "day",
        "encodedItems", "encodedToken", "passOnUnanswered",
    ]
    /// The variables that hold parts of a script. What is added to one has to begin as a string
    /// literal, whose values are looked at like all others, or be one of the lines below.
    nonisolated(unsafe) private static let scriptParts = #/\b(?:[Ss]cript|updates|lookup|properties|postCreateStatements|showCommand|moveCommand)\s*(?:\+=|\.append\()(?!\s*")/#
    /// What is handed to `change(…)`, which puts it into a script: the target, the reference and the lookup
    /// begin as a string literal, and the updates come from the variable that is looked at above. `setup:`,
    /// of `create(…)` too, is the text of the two date helpers.
    nonisolated(unsafe) private static let changeParts = #/\bchange\((?!"\w+",\s*"|_ )|\bsetup:(?!\s*(?:"|\(?(?:due|schedule)\?|setup\b|String\b))|\bchange\(".*\bupdates:(?!\s*updates\b)|\blookup(?:\s*=|:)(?!\s*(?:"|lookup\b|String\b))/#
    private static let addedStatements: Set<String> = [
        "updates += [due?.statement, schedule?.statement].compactMap { $0 }",
        "postCreateStatements += [schedule?.statement, due?.statement].compactMap { $0 }",
        "postCreateStatements.append(schedule.statement)",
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
                    || isEscapingCall(value)
                    || (value == "$0" && line.contains("areaRef.map"))
                if !allowed { unsafe.append(line.trimmingCharacters(in: .whitespaces)) }
            }
            let joined = line.replacing(#"+ "\n""#, with: "")
            let statement = line.trimmingCharacters(in: .whitespaces)
            if joined.contains(#/"\s*\+\s*[A-Za-z_(]|[\w)\]]\s*\+\s*"/#)
                || joined.contains(changeParts)
                || (joined.contains(scriptParts) && !addedStatements.contains(statement)) { unsafe.append(statement) }
        }
        return unsafe
    }

    /// The whole value is one escaping call: nothing follows the parenthesis that closes it.
    private static func isEscapingCall(_ value: String) -> Bool {
        guard let call = escapingCalls.first(where: { value.hasPrefix($0) }) else { return false }
        var depth = 1
        let rest = value.dropFirst(call.count).drop { character in
            if character == "(" { depth += 1 }
            if character == ")" { depth -= 1 }
            return depth > 0
        }
        return rest == ")"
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
            #"    set name of t to "\(escapeForAppleScript(a) + name + String(b))""#,
            "    script += name",
            "    script.append(name)",
            "    updates.append(name)",
            "    updates += [name]",
            "    properties += name",
            "    postCreateStatements.append(name)",
            "    showCommand += name",
            "    lookup = name",
            #"    try await change("targetTag", name, updates: updates)"#,
            #"    try await change("targetTag", "tag 1", lookup: name, updates: updates)"#,
            #"    try await change("targetTag", "tag 1", updates: [name])"#,
            #"    try await change("targetTag", "tag 1", setup: name, updates: updates)"#,
            #"    try await change(name, "tag 1", updates: updates)"#,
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
