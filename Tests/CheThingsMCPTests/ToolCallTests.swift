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
}
