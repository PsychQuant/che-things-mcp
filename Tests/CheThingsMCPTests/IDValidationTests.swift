import XCTest
@testable import CheThingsMCPCore

/// Issue 9: every tool that interpolates an id must refuse a malformed one before a script is
/// built or a URL is opened. The manager gets stand-ins that fail the test if they are reached,
/// so nothing here contacts Things.
final class IDValidationTests: XCTestCase {

    private static let badID = #"x" & y"#
    private static let goodID = "57BMhr9XYnzqypyo1uWFfY"

    private final class Probe: @unchecked Sendable {
        var scripts: [String] = []
        var urls: [URL] = []
    }

    private func makeManager(_ probe: Probe) -> ThingsManager {
        ThingsManager(
            runScript: { script in
                probe.scripts.append(script)
                throw ThingsError.scriptError("stand-in runner reached")
            },
            openURL: { url in probe.urls.append(url) })
    }

    private func assertRejected(
        _ name: String, file: StaticString = #filePath, line: UInt = #line,
        _ call: (ThingsManager) async throws -> Void
    ) async {
        let probe = Probe()
        do {
            try await call(makeManager(probe))
            XCTFail("\(name) accepted a malformed id", file: file, line: line)
        } catch ThingsError.invalidParameter {
            // expected
        } catch {
            XCTFail("\(name) threw \(error) instead of invalidParameter", file: file, line: line)
        }
        XCTAssertTrue(probe.scripts.isEmpty, "\(name) built and ran a script with a malformed id", file: file, line: line)
        XCTAssertTrue(probe.urls.isEmpty, "\(name) opened a URL with a malformed id", file: file, line: line)
    }

    // spectra-scenario: script-text / An id with other characters / an id that closes the literal
    func testEveryIDTakingToolRejectsAMalformedID() async {
        let id = Self.badID
        await assertRejected("updateTodo") { try await $0.updateTodo(id: id, name: "n") }
        await assertRejected("updateProject") { try await $0.updateProject(id: id, name: "n") }
        await assertRejected("completeTodo") { try await $0.completeTodo(id: id) }
        await assertRejected("cancelTodo") { try await $0.cancelTodo(id: id) }
        await assertRejected("cancelProject") { try await $0.cancelProject(id: id) }
        await assertRejected("editTodo") { try await $0.editTodo(id: id) }
        await assertRejected("editProject") { try await $0.editProject(id: id) }
        await assertRejected("deleteTodo") { try await $0.deleteTodo(id: id) }
        await assertRejected("deleteProject") { try await $0.deleteProject(id: id) }
        await assertRejected("updateArea") { try await $0.updateArea(id: id, name: "n") }
        await assertRejected("deleteArea") { try await $0.deleteArea(id: id) }
        await assertRejected("updateTag") { try await $0.updateTag(id: id, name: "n") }
        await assertRejected("deleteTag") { try await $0.deleteTag(id: id) }
        await assertRejected("moveTodo") { try await $0.moveTodo(id: id, toList: "Today") }
        await assertRejected("moveProject") { try await $0.moveProject(id: id, toArea: "a") }
        await assertRejected("showTodo") { try await $0.showTodo(id: id) }
        await assertRejected("showProject") { try await $0.showProject(id: id) }
        await assertRejected("getTodosInProject") { _ = try await $0.getTodosInProject(projectId: id) }
        await assertRejected("getTodosInArea") { _ = try await $0.getTodosInArea(areaId: id) }
        await assertRejected("getProjectsInArea") { _ = try await $0.getProjectsInArea(areaId: id) }
        await assertRejected("addChecklistItems") { try await $0.addChecklistItems(todoId: id, items: ["a"]) }
        await assertRejected("setChecklistItems") { try await $0.setChecklistItems(todoId: id, items: ["a"]) }
    }

    // spectra-scenario: script-text / One item of a batch has an id with other characters / two items
    func testABatchToolRefusesTheItemWithTheMalformedIDAndGoesOn() async {
        let ids = [Self.badID, Self.goodID]
        let calls: [(String, (ThingsManager) async -> ThingsManager.BatchResult)] = [
            ("completeTodosBatch", { await $0.completeTodosBatch(ids: ids) }),
            ("deleteTodosBatch", { await $0.deleteTodosBatch(ids: ids) }),
            ("moveTodosBatch", { await $0.moveTodosBatch(ids: ids, toList: "Today") }),
            ("updateTodosBatch", { await $0.updateTodosBatch(updates: ids.map { ["id": $0, "name": "n"] }) }),
        ]
        for (name, call) in calls {
            let probe = Probe()
            let manager = ThingsManager(runScript: { probe.scripts.append($0); return "" }, openURL: { probe.urls.append($0) })
            let result = await call(manager)
            XCTAssertEqual(result.results.map(\.success), [false, true], name)
            XCTAssertTrue(result.results.first?.error?.contains("Invalid") ?? false, "\(name): \(result.results.first?.error ?? "no error")")
            XCTAssertFalse(probe.scripts.isEmpty, name)
            XCTAssertTrue(probe.scripts.allSatisfy { $0.contains(Self.goodID) && !$0.contains("& y") }, name)
            XCTAssertEqual(probe.urls, [], name)
        }
    }

    // spectra-scenario: script-text / Checklist text and the token go into a URL / a token with an ampersand
    func testTheTokenIsPercentEncoded() async throws {
        let probe = Probe()
        let manager = makeManager(probe)
        await manager.setAuthToken("a&b=c+d")
        try await manager.addChecklistItems(todoId: Self.goodID, items: ["a"])
        XCTAssertTrue(try XCTUnwrap(probe.urls.first).absoluteString.hasSuffix("&auth-token=a%26b%3Dc%2Bd"))
    }

    func testAuthTokenCannotAddURLParameters() async throws {
        let probe = Probe()
        let manager = makeManager(probe)
        await manager.setAuthToken("tok&completed=true#x")
        try await manager.addChecklistItems(todoId: Self.goodID, items: ["a"])
        let items = URLComponents(url: try XCTUnwrap(probe.urls.first), resolvingAgainstBaseURL: false)?.queryItems ?? []
        XCTAssertFalse(items.contains { $0.name == "completed" }, "token text became a URL parameter")
        XCTAssertEqual(items.first(where: { $0.name == "auth-token" })?.value, "tok&completed=true#x")
    }

    func testChecklistItemsCannotAddURLParameters() async throws {
        // `.urlQueryAllowed` leaves `&` and `=` unencoded, so item text could append parameters.
        let probe = Probe()
        let manager = makeManager(probe)
        try await manager.addChecklistItems(todoId: Self.goodID, items: ["milk&completed=true"])
        try await manager.setChecklistItems(todoId: Self.goodID, items: ["eggs=1&canceled=true"])
        XCTAssertEqual(probe.urls.count, 2)
        for url in probe.urls {
            let names = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.map(\.name) ?? []
            XCTAssertFalse(names.contains("completed") || names.contains("canceled"),
                           "item text became a URL parameter: \(url)")
            XCTAssertEqual(URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "id" })?.value, Self.goodID)
        }
    }
}
