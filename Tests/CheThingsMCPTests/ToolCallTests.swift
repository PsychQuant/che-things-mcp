import Foundation
import MCP
import XCTest
@testable import CheThingsMCPCore

/// Tool calls as a client makes them: JSON in, text out. The manager gets stand-ins for the script
/// runner and the URL opener, so nothing here contacts Things 3.
final class ToolCallTests: XCTestCase {

    private static let id = "57BMhr9XYnzqypyo1uWFfY"

    private final class Probe: @unchecked Sendable {
        var scripts: [String] = []
        var urls: [URL] = []
    }

    /// Calls `tool` with the arguments in `json`. Every script answers "found".
    private func call(_ tool: String, _ json: String) async throws -> (text: String, isError: Bool, probe: Probe) {
        let probe = Probe()
        let manager = ThingsManager(runScript: { probe.scripts.append($0); return "found" },
                                    openURL: { probe.urls.append($0) })
        await manager.setAuthToken("token")
        let server = try await CheThingsMCPServer(thingsManager: manager)
        let arguments = try JSONDecoder().decode([String: Value].self, from: Data(json.utf8))
        let result = await server.executeToolCall(.init(name: tool, arguments: arguments))
        guard case .text(let text, _, _)? = result.content.first else { throw ThingsError.notFound("text reply") }
        return (text, result.isError ?? false, probe)
    }

    private static func json(_ text: String) throws -> String {
        String(decoding: try JSONEncoder().encode(text), as: UTF8.self)
    }

    // MARK: - Replies (issue 25)

    // spectra-scenario: tool-replies / A name has characters that JSON escapes / names with a quote, a backslash and a line break
    func testRepliesThatQuoteANameAreJSON() async throws {
        for name in [#"The "big" one"#, #"a\b"#, "a\nb", "plain/name"] {
            let value = try Self.json(name)
            let calls = [
                ("move_todo", #"{"id": "\#(Self.id)", "to_project": \#(value)}"#),
                ("move_todo", #"{"id": "\#(Self.id)", "to_list": \#(value)}"#),
                ("move_project", #"{"id": "\#(Self.id)", "to_area": \#(value)}"#),
                ("show_list", #"{"name": \#(value)}"#),
            ]
            for (tool, arguments) in calls {
                let reply = try await call(tool, arguments)
                let parsed = try? JSONSerialization.jsonObject(with: Data(reply.text.utf8)) as? [String: Any]
                XCTAssertEqual(parsed?["success"] as? Bool, true, "\(tool) \(name): \(reply.text)")
                XCTAssertTrue((parsed?["message"] as? String)?.contains(name) ?? false, "\(tool) \(name): \(reply.text)")
            }
        }
    }

    // MARK: - Argument types (issue 20)

    /// `ending` is what the type check adds to its errors (issue 29); an error from elsewhere does not have it.
    private func assertRefused(_ tool: String, _ json: String, _ message: String,
                               ending: String = "The whole call was refused; nothing was done.",
                               file: StaticString = #filePath, line: UInt = #line) async throws {
        let reply = try await call(tool, json)
        XCTAssertTrue(reply.isError, "\(tool) \(json) was accepted: \(reply.text)", file: file, line: line)
        XCTAssertTrue(reply.text.hasPrefix("Error: Invalid parameter: \(message)"), reply.text, file: file, line: line)
        XCTAssertTrue(reply.text.hasSuffix(ending), reply.text, file: file, line: line)
        XCTAssertTrue(reply.probe.scripts.isEmpty && reply.probe.urls.isEmpty, "\(tool) \(json) reached Things", file: file, line: line)
    }

    // spectra-scenario: tool-arguments / A value has another type than the schema / values of the wrong type
    func testAValueOfTheWrongTypeIsRefused() async throws {
        try await assertRefused("add_todo", #"{"name": "n", "project": "", "due_date": 20270412}"#, "due_date must be text, not a number")
        try await assertRefused("add_todo", #"{"name": "n", "project": "", "when": 5}"#, "when must be text, not a number")
        try await assertRefused("update_todo", #"{"id": "\#(Self.id)", "tags": [1]}"#, "tags[0] must be text, not a number")
        try await assertRefused("update_todo", #"{"id": "\#(Self.id)", "tags": "a"}"#, "tags must be a list, not text")
        try await assertRefused("complete_todo", #"{"id": "\#(Self.id)", "completed": "false"}"#, "completed must be true or false, not text")
        try await assertRefused("set_checklist_items", #"{"id": "\#(Self.id)", "items": [{"title": "a"}]}"#, "items[0] must be text, not an object")
        // The same check covers the other tools and types.
        try await assertRefused("add_project", #"{"name": "n", "when": 1.5}"#, "when must be text, not a number")
        try await assertRefused("search_todos", #"{"query": ["a"]}"#, "query must be text, not a list")
        try await assertRefused("cancel_project", #"{"id": "\#(Self.id)", "canceled": 0}"#, "canceled must be true or false, not a number")
        try await assertRefused("show_list", #"{"name": true}"#, "name must be text, not true or false")
        try await assertRefused("get_todos_in_area", #"{"area_id": 7}"#, "area_id must be text, not a number")
    }

    // spectra-scenario: tool-arguments / A value has another type than the schema / one wrong value in a batch
    func testOneWrongValueRefusesTheWholeBatch() async throws {
        try await assertRefused("create_todos_batch",
                                #"{"items": [{"name": "a", "project": ""}, {"name": "b", "project": "", "due_date": 20270412}]}"#,
                                "items[1].due_date must be text, not a number")
        try await assertRefused("update_todos_batch", #"{"updates": [{"id": "\#(Self.id)", "tags": ["a", 2]}]}"#,
                                "updates[0].tags[1] must be text, not a number")
        try await assertRefused("create_todos_batch", #"{"items": ["a"]}"#, "items[0] must be an object, not text")
        for tool in ["complete_todos_batch", "delete_todos_batch", "move_todos_batch"] {
            try await assertRefused(tool, #"{"ids": ["\#(Self.id)", 2]}"#, "ids[1] must be text, not a number")
        }
    }

    // spectra-scenario: tool-arguments / A value has another type than the schema / the description of the tool
    func testTheDescriptionOfTheBatchToolSaysThatTheWholeCallIsRefused() throws {
        let tool = try XCTUnwrap(CheThingsMCPServer.defineTools().first { $0.name == "create_todos_batch" })
        XCTAssertTrue(tool.description?.contains("a value of the wrong type refuses the whole call") ?? false, tool.description ?? "")
    }

    // spectra-scenario: tool-arguments / A value has another type than the schema / a text that the library takes for a data URL
    func testATextThatTheLibraryTakesForADataURLIsRefusedNotSkipped() async throws {
        for notes in ["data:text/plain,hello", "data: age, sex and income"] {
            try await assertRefused("update_todo", #"{"id": "\#(Self.id)", "notes": "\#(notes)"}"#,
                                    "notes must be text, not binary data (most text that begins with \"data:\" and has a comma arrives as that; begin it in another way)")
        }
        let reply = try await call("update_todo", #"{"id": "\#(Self.id)", "notes": "see data:text/plain,hello"}"#)
        XCTAssertFalse(reply.isError, reply.text)
    }

    // spectra-scenario: tool-arguments / An argument is null / null for a due date and for a name
    func testNullCountsAsNotGiven() async throws {
        let created = try await call("add_todo", #"{"name": "n", "project": "", "due_date": null, "tags": null}"#)
        XCTAssertFalse(created.isError, created.text)
        XCTAssertEqual(created.probe.scripts.count, 1)
        XCTAssertFalse(created.probe.scripts.joined().contains("due date"))
        try await assertRefused("add_todo", #"{"name": null, "project": ""}"#, "name is required", ending: "name is required")
        try await assertRefused("update_todo", #"{"id": "\#(Self.id)", "tags": [null]}"#, "tags[0] must be text, not null")
        let batch = try await call("create_todos_batch", #"{"items": [{"name": "a", "project": null, "due_date": null}]}"#)
        XCTAssertTrue(batch.text.contains(#""succeeded" : 1"#), batch.text)
    }

    func testValuesOfTheRightTypeAndUnknownArgumentsPass() async throws {
        let reply = try await call("complete_todo", #"{"id": "\#(Self.id)", "completed": false, "extra": 1}"#)
        XCTAssertFalse(reply.isError, reply.text)
        XCTAssertTrue(reply.text.contains("incomplete"), reply.text)
        let checklist = try await call("add_checklist_items", #"{"id": "\#(Self.id)", "items": ["a", "b"]}"#)
        XCTAssertEqual(checklist.probe.urls.count, 1, checklist.text)
    }

    /// The check refuses what it does not know, so a schema with another type would refuse every value.
    func testTheCheckKnowsEveryTypeInTheSchemas() {
        func types(_ schema: Value) -> [String] {
            let fields = schema.objectValue ?? [:]
            let inner = (fields["properties"]?.objectValue ?? [:]).map(\.value) + [fields["items"]].compactMap { $0 }
            return [fields["type"]?.stringValue ?? "none"] + inner.flatMap(types)
        }
        for tool in CheThingsMCPServer.defineTools() {
            XCTAssertEqual(Set(types(tool.inputSchema)).subtracting(["string", "boolean", "array", "object"]), [], tool.name)
        }
    }
}
