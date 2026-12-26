import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 13: Things 3 takes the tags of an item as one text, with commas between the names.
/// Stand-ins replace the script runner, so nothing here contacts Things 3.
final class TagNamesTests: XCTestCase {

    private static let id = "ExampleToDoId000000001"

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    private func manager() -> (ThingsManager, Recorder) {
        let recorder = Recorder()
        return (ThingsManager(runScript: { recorder.scripts.append($0); return "found" }, openURL: { _ in }), recorder)
    }

    // spectra-scenario: tag-names / Tags are set / a name with a comma in every tool
    func testANameWithACommaIsRefusedInEveryTool() async throws {
        let id = Self.id
        let tools: [(String, (ThingsManager, [String]) async throws -> Void)] = [
            ("addTodo", { _ = try await $0.addTodo(name: "n", tags: $1, projectName: "p") }),
            ("updateTodo", { try await $0.updateTodo(id: id, tags: $1) }),
            ("addProject", { _ = try await $0.addProject(name: "n", tags: $1) }),
            ("updateProject", { try await $0.updateProject(id: id, tags: $1) }),
            ("addArea", { _ = try await $0.addArea(name: "n", tags: $1) }),
            ("updateArea", { try await $0.updateArea(id: id, tags: $1) }),
        ]
        for name in ["a, b", "a,b", "a,\u{301}b"] {
            for (tool, call) in tools {
                let (manager, recorder) = manager()
                do {
                    try await call(manager, ["ok", name])
                    XCTFail("\(tool) took \(name)")
                } catch ThingsError.invalidParameter(let message),
                        ThingsError.creationFailed(.nothing, cause: .invalidParameter(let message)) {
                    XCTAssertTrue(message.contains(name) && message.contains("comma"), "\(tool): \(message)")
                }
                XCTAssertEqual(recorder.scripts, [], tool)
            }

            let (manager, recorder) = manager()
            let created = await manager.createTodosBatch(items: [["name": "n", "project": "p", "tags": ["ok", name]]])
            let updated = await manager.updateTodosBatch(updates: [["id": id, "tags": ["ok", name]]])
            for result in [created, updated] {
                XCTAssertEqual(result.failed, 1)
                XCTAssertTrue(result.results.first?.error?.contains(name) ?? false, "\(result)")
            }
            XCTAssertEqual(recorder.scripts, [])
        }
    }

    // spectra-scenario: tag-names / Tags are set / names without a comma
    func testOtherNamesAreWrittenAsTheyWereGiven() async throws {
        let (manager, recorder) = manager()
        try await manager.updateTodo(id: Self.id, tags: ["home", "重要，急"])
        XCTAssertTrue(recorder.scripts.first?.contains("set tag names of targetTodo to \"home, 重要，急\"") ?? false, "\(recorder.scripts)")
    }
}
