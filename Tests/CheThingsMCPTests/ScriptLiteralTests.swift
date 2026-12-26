import XCTest
@testable import CheThingsMCPCore

/// Issue 9: free-text values that are not ids — tags, list names that are not built-in lists —
/// must reach the script as escaped string literals. The
/// stand-in runner records the generated script and stops before anything reaches Things.
final class ScriptLiteralTests: XCTestCase {

    private static let id = "ExampleToDoId000000001"
    private static let hostile = #"x" & y \ z"#

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    private func scripts(_ call: (ThingsManager) async throws -> Void) async -> [String] {
        let recorder = Recorder()
        let manager = ThingsManager(
            runScript: { script in
                recorder.scripts.append(script)
                throw ThingsError.scriptError("stop")
            },
            openURL: { _ in })
        _ = try? await call(manager)
        return recorder.scripts
    }

    private func assertOnlyEscaped(_ scripts: [String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertFalse(scripts.isEmpty, "no script was generated", file: file, line: line)
        let all = scripts.joined(separator: "\n")
        XCTAssertTrue(all.contains(AppleScriptText.literal(Self.hostile)),
                      "value is not present as an escaped literal", file: file, line: line)
        XCTAssertFalse(all.contains(#""\#(Self.hostile)""#),
                       "value is present unescaped", file: file, line: line)
    }

    func testTagsAreEscapedInEveryTool() async {
        let tags = [Self.hostile]
        assertOnlyEscaped(await scripts { _ = try await $0.addTodo(name: "n", tags: tags) })
        assertOnlyEscaped(await scripts { _ = try await $0.addProject(name: "n", tags: tags) })
        assertOnlyEscaped(await scripts { try await $0.updateTodo(id: Self.id, tags: tags) })
        assertOnlyEscaped(await scripts { try await $0.updateProject(id: Self.id, tags: tags) })
        assertOnlyEscaped(await scripts { _ = try await $0.addArea(name: "n", tags: tags) })
        assertOnlyEscaped(await scripts { try await $0.updateArea(id: Self.id, tags: tags) })
    }

    func testListNamesThatAreNotBuiltInAreEscaped() async {
        assertOnlyEscaped(await scripts { try await $0.moveTodo(id: Self.id, toList: Self.hostile) })
    }

    /// The script without what stands inside its string literals, read scalar by scalar as
    /// AppleScript does, and the texts of those literals. Nil when a literal does not end.
    private func split(_ script: String) -> (skeleton: String, texts: [String])? {
        var skeleton = String.UnicodeScalarView(), texts: [String] = [], text: String.UnicodeScalarView?
        var scalars = script.unicodeScalars.makeIterator()
        while let scalar = scalars.next() {
            guard text != nil else {
                skeleton.append(scalar)
                if scalar == "\"" { text = String.UnicodeScalarView() }
                continue
            }
            switch scalar {
            case "\\":
                guard let next = scalars.next(), next == "\\" || next == "\"" else { return nil }
                text!.append(next)
            case "\"":
                skeleton.append(scalar)
                texts.append(String(text!))
                text = nil
            default: text!.append(scalar)
            }
        }
        return text == nil ? (String(skeleton), texts) : nil
    }

    // spectra-scenario: script-text / Text with characters that AppleScript reads / 300 random texts in every tool
    func testRandomTextNeverLeavesItsLiteralInAnyTool() async throws {
        let seed: UInt64 = 9_2026
        var random = SeededGenerator(seed: seed)
        let pieces = ["\"", "\\", "\u{1F}", "\u{1E}", "\u{301}", "\u{FE0F}", "\u{200D}", "\u{20E3}", "\u{1F3FB}", "\n", "\r\n", " & ", "x", "漢", "é", "👩", "return 1"]
        let tools: [(String, (ThingsManager, String) async throws -> Void)] = [
            ("addTodo", { _ = try await $0.addTodo(name: $1, notes: $1, tags: [$1], listName: $1) }),
            ("addTodo(project)", { _ = try await $0.addTodo(name: "n", projectName: $1) }),
            ("addTodo(area)", { _ = try await $0.addTodo(name: "n", areaName: $1) }),
            ("addProject", { _ = try await $0.addProject(name: $1, notes: $1, tags: [$1], areaName: $1) }),
            ("updateTodo", { try await $0.updateTodo(id: Self.id, name: $1, notes: $1, tags: [$1]) }),
            ("updateProject", { try await $0.updateProject(id: Self.id, name: $1, notes: $1, tags: [$1]) }),
            ("addArea", { _ = try await $0.addArea(name: $1, tags: [$1]) }),
            ("updateArea", { try await $0.updateArea(id: Self.id, name: $1, tags: [$1]) }),
            ("addTag", { _ = try await $0.addTag(name: $1, parentTagName: $1) }),
            ("updateTag", { try await $0.updateTag(id: Self.id, name: $1, parentTagName: $1) }),
            ("moveTodo(list)", { try await $0.moveTodo(id: Self.id, toList: $1) }),
            ("moveTodo(project)", { try await $0.moveTodo(id: Self.id, toProject: $1) }),
            ("createTodosBatch", { _ = await $0.createTodosBatch(items: [["name": $1, "notes": $1, "tags": [$1], "list": $1]]) }),
            ("createTodosBatch(project)", { _ = await $0.createTodosBatch(items: [["name": "n", "project": $1]]) }),
            ("createTodosBatch(area)", { _ = await $0.createTodosBatch(items: [["name": "n", "area": $1]]) }),
            ("updateTodosBatch", { _ = await $0.updateTodosBatch(updates: [["id": Self.id, "name": $1, "notes": $1, "tags": [$1]]]) }),
            ("moveTodosBatch(list)", { _ = await $0.moveTodosBatch(ids: [Self.id], toList: $1) }),
            ("moveTodosBatch(project)", { _ = await $0.moveTodosBatch(ids: [Self.id], toProject: $1) }),
            ("moveProject", { try await $0.moveProject(id: Self.id, toArea: $1) }),
            ("showList", { try await $0.showList(name: $1) }),
            ("showQuickEntry", { try await $0.showQuickEntry(name: $1, notes: $1, listName: $1) }),
            ("getTodosInProject", { _ = try await $0.getTodosInProject(projectName: $1) }),
            ("getTodosInArea", { _ = try await $0.getTodosInArea(areaName: $1) }),
            ("getProjectsInArea", { _ = try await $0.getProjectsInArea(areaName: $1) }),
        ]
        func generated(_ tool: (ThingsManager, String) async throws -> Void, _ value: String) async -> [String] {
            let recorder = Recorder()
            let manager = ThingsManager(runScript: { recorder.scripts.append($0); return "found" }, openURL: { _ in })
            _ = try? await tool(manager, value)
            return recorder.scripts
        }
        for (name, tool) in tools {
            let plain = try await generated(tool, "x").map { try XCTUnwrap(split($0)).skeleton }
            XCTAssertFalse(plain.isEmpty, name)
            for round in 0..<300 {
                let value = "v" + (0..<Int.random(in: 1...6, using: &random)).map { _ in pieces.randomElement(using: &random)! }.joined()
                let context = "seed \(seed), \(name), round \(round): \(value.unicodeScalars.map { String($0.value, radix: 16) })"
                let scripts = await generated(tool, value)
                let parts = scripts.map(split)
                XCTAssertEqual(parts.map { $0?.skeleton }, plain, context)
                let expected = String(String.UnicodeScalarView(value.unicodeScalars.map { $0 == "\u{1F}" || $0 == "\u{1E}" ? " " : $0 }))
                XCTAssertTrue(parts.contains { $0?.texts.contains { Array($0.unicodeScalars) == Array(expected.unicodeScalars) } ?? false }, context)
            }
        }
    }
}
