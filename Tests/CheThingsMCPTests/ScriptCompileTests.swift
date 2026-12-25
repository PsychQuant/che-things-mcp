import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Compiles every script the tools generate with `osacompile`. Compiling reads the Things 3
/// scripting dictionary but sends no Apple Event, so it needs no Automation permission; it
/// catches syntax errors in generated source that unit tests cannot see. Skipped unless
/// `CHE_THINGS_COMPILE=1` (each compile takes a few seconds) and Things 3 is installed.
final class ScriptCompileTests: XCTestCase {

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CHE_THINGS_COMPILE"] == "1",
                          "set CHE_THINGS_COMPILE=1 to compile generated scripts")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: "/Applications/Things3.app"),
                          "Things 3 is not installed")
    }

    /// One named case per generated script path. Each case must produce at least one script, so a
    /// case that stops failing early (and would otherwise be skipped silently) fails the test.
    private func generatedScripts() async throws -> [(name: String, script: String)] {
        let recorder = Recorder()
        let manager = ThingsManager(
            runScript: { script in recorder.scripts.append(script); return "" },
            openURL: { _ in })
        let id = "57BMhr9XYnzqypyo1uWFfY"
        // Hostile text in every text field, including a line break. Date fields use real dates: any
        // other text is refused before a script is built (AppleScriptDateTests).
        let text = "x\" & y \\ z|||w###v\nsecond line"
        let cases: [(String, (ThingsManager) async throws -> Void)] = [
            ("getInbox", { _ = try await $0.getInbox() }),
            ("getToday", { _ = try await $0.getToday() }),
            ("getUpcoming", { _ = try await $0.getUpcoming() }),
            ("getAnytime", { _ = try await $0.getAnytime() }),
            ("getSomeday", { _ = try await $0.getSomeday() }),
            ("getLogbook", { _ = try await $0.getLogbook() }),
            ("getProjects", { _ = try await $0.getProjects() }),
            ("getAreas", { _ = try await $0.getAreas() }),
            ("getTags", { _ = try await $0.getTags() }),
            ("searchTodos", { _ = try await $0.searchTodos(query: text) }),
            ("getSelectedTodos", { _ = try await $0.getSelectedTodos() }),
            ("getTodosInProject(id)", { _ = try await $0.getTodosInProject(projectId: id) }),
            ("getTodosInProject(name)", { _ = try await $0.getTodosInProject(projectName: text) }),
            ("getTodosInArea(id)", { _ = try await $0.getTodosInArea(areaId: id) }),
            ("getTodosInArea(name)", { _ = try await $0.getTodosInArea(areaName: text) }),
            ("getProjectsInArea(id)", { _ = try await $0.getProjectsInArea(areaId: id) }),
            ("getProjectsInArea(name)", { _ = try await $0.getProjectsInArea(areaName: text) }),
            ("addTodo", { _ = try await $0.addTodo(name: text, notes: text, dueDate: "2026-10-19", tags: [text],
                                                   listName: text, projectName: text, areaName: text, when: "tomorrow") }),
            ("addTodo(area)", { _ = try await $0.addTodo(name: text, areaName: text) }),
            ("addTodo(list)", { _ = try await $0.addTodo(name: text, listName: text) }),
            ("addProject", { _ = try await $0.addProject(name: text, notes: text, tags: [text], areaName: text, when: "2027-04-12") }),
            ("updateTodo", { try await $0.updateTodo(id: id, name: text, notes: text, dueDate: "2026-10-19", tags: [text], when: "2026-10-20") }),
            ("updateProject", { try await $0.updateProject(id: id, name: text, notes: text, tags: [text]) }),
            ("completeTodo", { try await $0.completeTodo(id: id) }),
            ("cancelTodo", { try await $0.cancelTodo(id: id) }),
            ("cancelProject", { try await $0.cancelProject(id: id) }),
            ("editTodo", { try await $0.editTodo(id: id) }),
            ("editProject", { try await $0.editProject(id: id) }),
            ("deleteTodo", { try await $0.deleteTodo(id: id) }),
            ("deleteProject", { try await $0.deleteProject(id: id) }),
            ("addArea", { _ = try await $0.addArea(name: text, tags: [text]) }),
            ("updateArea", { try await $0.updateArea(id: id, name: text, tags: [text]) }),
            ("deleteArea", { try await $0.deleteArea(id: id) }),
            ("addTag", { _ = try await $0.addTag(name: text, parentTagName: text) }),
            ("updateTag", { try await $0.updateTag(id: id, name: text, parentTagName: text) }),
            ("deleteTag", { try await $0.deleteTag(id: id) }),
            ("moveTodo(list)", { try await $0.moveTodo(id: id, toList: text) }),
            ("moveTodo(project)", { try await $0.moveTodo(id: id, toProject: text) }),
            ("moveProject", { try await $0.moveProject(id: id, toArea: text) }),
            ("showTodo", { try await $0.showTodo(id: id) }),
            ("showProject", { try await $0.showProject(id: id) }),
            ("showList", { try await $0.showList(name: text) }),
            ("showQuickEntry", { try await $0.showQuickEntry(name: text, notes: text, when: "today", listName: text) }),
        ]
        var named: [(name: String, script: String)] = []
        for (name, call) in cases {
            let before = recorder.scripts.count
            do { try await call(manager) } catch let error as ThingsError {
                // Parsing the stand-in's empty reply may fail after the script was built; that is fine.
                // An error before any script was built is not.
                if recorder.scripts.count == before { XCTFail("\(name) built no script: \(error)") }
            }
            XCTAssertGreaterThan(recorder.scripts.count, before, "\(name) produced no script")
            named += recorder.scripts[before...].map { (name, $0) }
        }
        // searchTodos and getTodosInArea stop after the first script when the stand-in returns no to-dos,
        // so their other scripts are never built above; the fixed scripts are listed directly (issue 6).
        named += [("openTodosScript", ThingsManager.openTodosScript),
                  ("projectIdsScript", ThingsManager.projectIdsScript),
                  ("todoContainersScript", ThingsManager.todoContainersScript)]
        return named
    }

    func testEveryGeneratedScriptCompiles() async throws {
        let scripts = try await generatedScripts()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("che-things-compile-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        for (index, (name, script)) in scripts.enumerated() {
            let source = dir.appendingPathComponent("s\(index).applescript")
            try script.write(to: source, atomically: true, encoding: .utf8)
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osacompile")
            process.arguments = ["-o", dir.appendingPathComponent("s\(index).scpt").path, source.path]
            let errors = Pipe()
            process.standardError = errors
            try process.run()
            process.waitUntilExit()
            let message = String(data: errors.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            XCTAssertEqual(process.terminationStatus, 0, "\(name) (script \(index)) does not compile: \(message)\n\(script)")
        }
    }
}
