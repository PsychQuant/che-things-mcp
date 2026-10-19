import XCTest
@testable import CheThingsMCPCore

/// Issue 6: the to-do and project read tools share bulk script builders instead of reading each
/// property of each item with its own Apple Event.
final class BulkReadScriptTests: XCTestCase {

    private static let id = "57BMhr9XYnzqypyo1uWFfY"

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    private func scripts(_ call: (ThingsManager) async throws -> Void) async -> [String] {
        let recorder = Recorder()
        let manager = ThingsManager(runScript: { recorder.scripts.append($0); return "" }, openURL: { _ in })
        _ = try? await call(manager)
        return recorder.scripts
    }

    func testToDoContainerToolsUseTheSharedBuilder() async {
        let cases: [(String, String, (ThingsManager) async throws -> Void)] = [
            ("today", #"to dos of list id "TMTodayListSource""#, { _ = try await $0.getToday() }),
            ("project id", #"to dos of project id "\#(Self.id)""#, { _ = try await $0.getTodosInProject(projectId: Self.id) }),
            ("project name", #"to dos of project "a \"b\"""#, { _ = try await $0.getTodosInProject(projectName: #"a "b""#) }),
            ("area id", #"to dos of area id "\#(Self.id)""#, { _ = try await $0.getTodosInArea(areaId: Self.id) }),
            ("area name", #"to dos of area "n""#, { _ = try await $0.getTodosInArea(areaName: "n") }),
            ("selection", "selected to dos", { _ = try await $0.getSelectedTodos() }),
        ]
        for (name, collection, call) in cases {
            let generated = await scripts(call)
            XCTAssertEqual(generated, [ThingsManager.todosScript(collection: collection)], name)
        }
    }

    func testOpenToDosEvaluateTheQueryOnceAndFillContainersById() async throws {
        let f = AppleScriptText.fieldSeparator, r = AppleScriptText.recordSeparator
        func rec(_ fields: [String]) -> String { fields.joined(separator: f) + r }
        let todos = rec(["T1", "buy milk", "", "open", "", "", "", "", "", ""])
            + rec(["T2", "milk the cow", "note", "open", "farm", "", "", "", "", ""])
            + rec(["T3", "unrelated", "", "open", "", "", "", "", "", ""])
        let containers = rec(["project", "Groceries", "T1,T9"]) + rec(["area", "Farm", "T2"])
        let recorder = Recorder()
        let manager = ThingsManager(runScript: { script in
            recorder.scripts.append(script)
            if script == ThingsManager.openTodosScript { return todos }
            if script == ThingsManager.todoContainersScript { return containers }
            return ""
        }, openURL: { _ in })

        let found = try await manager.searchTodos(query: "milk")
        XCTAssertEqual(found.map(\.id), ["T1", "T2"])
        XCTAssertEqual(found.first?.projectName, "Groceries")
        XCTAssertNil(found.first?.areaName)
        XCTAssertEqual(found.last?.areaName, "Farm")
        XCTAssertNil(found.last?.projectName)
        // The open-to-do query is evaluated by one script; the other reads containers.
        XCTAssertEqual(recorder.scripts, [ThingsManager.openTodosScript, ThingsManager.todoContainersScript])
        XCTAssertEqual(ThingsManager.openTodosScript.components(separatedBy: "whose status is open").count - 1, 1)
    }

    func testProjectToolsUseTheSharedProjectBuilder() async {
        let cases: [(String, String?, (ThingsManager) async throws -> Void)] = [
            ("all projects", nil, { _ = try await $0.getProjects() }),
            ("area id", #"area id "\#(Self.id)""#, { _ = try await $0.getProjectsInArea(areaId: Self.id) }),
            ("area name", #"area "a \"b\"""#, { _ = try await $0.getProjectsInArea(areaName: #"a "b""#) }),
        ]
        for (name, areaRef, call) in cases {
            let generated = await scripts(call)
            XCTAssertEqual(generated, [ThingsManager.projectsScript(areaRef: areaRef)], name)
        }
    }

    func testTheProjectBuilderAvoidsTheFailingProjectsOfAreaForm() {
        // `projects of <area>` fails with -1728 on current Things (issue 14); areas are matched by id
        // through `to dos of areas`, which lists the projects in each area.
        for areaRef in [nil, #"area id "\#(Self.id)""#] {
            let script = ThingsManager.projectsScript(areaRef: areaRef)
            XCTAssertFalse(script.contains("projects of area"), "\(areaRef ?? "nil")")
            XCTAssertTrue(script.contains("set areaTodoIds to id of to dos of areas"))
            XCTAssertFalse(script.contains("repeat with p in projects"), "per-item project loop")
        }
        XCTAssertTrue(ThingsManager.projectsScript(areaRef: #"area id "\#(Self.id)""#)
            .contains(#"set targetAreaId to id of area id "\#(Self.id)""#))
    }

    func testTheToDoBuilderReadsInBulkAndTestsForMissingDates() {
        let script = ThingsManager.todosScript(collection: "selected to dos")
        // Bulk reads of the whole collection, not one Apple Event per item per property.
        XCTAssertTrue(script.contains("set allIds to id of selected to dos"))
        XCTAssertTrue(script.contains("set allDueDates to due date of selected to dos"))
        // An empty date is tested for, not coerced (`missing value as string` is the text "missing value").
        XCTAssertTrue(script.contains("if item i of allDueDates is not missing value"))
        XCTAssertFalse(script.contains("due date of t as string"))
    }
}
