import XCTest
@testable import CheThingsMCPCore

/// Issue 6: the to-do and project read tools share bulk script builders instead of reading each
/// property of each item with its own Apple Event.
final class BulkReadScriptTests: XCTestCase {

    private static let id = "ExampleToDoId000000001"

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    private static let oneToDo = ["T1", "n", "", "open", "", "", "", "", "", ""]
        .joined(separator: AppleScriptText.fieldSeparator) + AppleScriptText.recordSeparator

    private func scripts(_ call: (ThingsManager) async throws -> Void, reply: String = "") async -> [String] {
        let recorder = Recorder()
        let manager = ThingsManager(runScript: { recorder.scripts.append($0); return $0 == ThingsManager.projectIdsScript || $0 == ThingsManager.todoContainersScript ? "" : reply }, openURL: { _ in })
        _ = try? await call(manager)
        return recorder.scripts
    }

    func testToDoContainerToolsUseTheSharedBuilder() async {
        // Lists and the selection may contain completed to-dos, which `to dos of projects` and
        // `to dos of areas` do not list, so they keep reading project and area names themselves.
        let today = await scripts { _ = try await $0.getToday() }
        XCTAssertEqual(today, [ThingsManager.todosScript(collection: #"to dos of list id "TMTodayListSource""#)])
        let selection = await scripts { _ = try await $0.getSelectedTodos() }
        XCTAssertEqual(selection, [ThingsManager.selectedTodosScript])
        // A project or area lists only open to-dos, so names come from the container lists by id.
        // The scripts of an area include the ids of all projects, to leave its projects out (issue 16).
        let byContainer: [(String, String, (ThingsManager) async throws -> Void)] = [
            ("project id", #"to dos of project id "\#(Self.id)""#, { _ = try await $0.getTodosInProject(projectId: Self.id) }),
            ("project name", #"to dos of project "a \"b\"""#, { _ = try await $0.getTodosInProject(projectName: #"a "b""#) }),
            ("area id", #"to dos of area id "\#(Self.id)""#, { _ = try await $0.getTodosInArea(areaId: Self.id) }),
            ("area name", #"to dos of area "n""#, { _ = try await $0.getTodosInArea(areaName: "n") }),
        ]
        for (name, collection, call) in byContainer {
            let generated = await scripts(call, reply: Self.oneToDo)
            let projectIds = name.hasPrefix("area") ? [ThingsManager.projectIdsScript] : []
            XCTAssertEqual(generated, [ThingsManager.todosScript(collection: collection, readContainers: false)]
                           + projectIds + [ThingsManager.todoContainersScript], name)
        }
    }

    func testToDosOfAProjectGetContainerNamesById() async throws {
        let f = AppleScriptText.fieldSeparator, r = AppleScriptText.recordSeparator
        let containers = ["project", "Groceries", "T1"].joined(separator: f) + r
        let manager = ThingsManager(runScript: { script in
            script == ThingsManager.todoContainersScript ? containers : Self.oneToDo
        }, openURL: { _ in })
        let todos = try await manager.getTodosInProject(projectId: Self.id)
        XCTAssertEqual(todos.map(\.id), ["T1"])
        XCTAssertEqual(todos.first?.projectName, "Groceries")
        XCTAssertNil(todos.first?.areaName)
    }

    func testTheSelectionIsReadOnceAndItsEmptyDatesAreEmpty() {
        // `selected to dos` changes with the user's clicks; reading it once per bulk property could
        // pair one to-do's id with another's name. A bulk read on the snapshot list fails (-1728),
        // so the snapshot is read item by item (verify finding on issue 6).
        let script = ThingsManager.selectedTodosScript
        XCTAssertEqual(script.components(separatedBy: "selected to dos").count - 1, 1)
        XCTAssertTrue(script.contains("set selectedItems to selected to dos"))
        XCTAssertFalse(script.contains("due date of t as string"), "missing value as string is the text \"missing value\"")
        XCTAssertTrue(script.contains("if dueValue is not missing value"))
    }

    func testTheContainerScriptRestoresTextItemDelimiters() {
        let script = ThingsManager.todoContainersScript
        XCTAssertTrue(script.contains("set savedDelimiters to AppleScript's text item delimiters"))
        XCTAssertTrue(script.contains("set AppleScript's text item delimiters to savedDelimiters"))
    }

    func testTheProjectScriptReadsAreasPerProjectWhenAreasDoNotListTheirProjects() {
        // Project areas come from `id of to dos of areas` listing projects. When that leaves out a
        // project that has an area, the area is read project by project, as 1.7.1 did, instead of
        // being lost (verify findings on issue 6).
        for areaRef in [nil, #"area id "\#(Self.id)""#] {
            let script = ThingsManager.projectsScript(areaRef: areaRef)
            XCTAssertTrue(script.contains("set projectsWithArea to count of (area of projects)"))
            XCTAssertTrue(script.contains("if projectsMatched is not projectsWithArea then\n"))
            XCTAssertTrue(script.contains("set projAreaRef to area of project id (item i of allIds)"))
            XCTAssertFalse(script.replacingOccurrences(of: ThingsManager.passOnUnanswered, with: "").contains("then error"),
                           "a call that worked before must not fail")
        }
    }

    func testWithoutContainersTheBuilderReadsNoProjectOrAreaNames() {
        let script = ThingsManager.todosScript(collection: "to dos of area id \"x\"", readContainers: false)
        XCTAssertFalse(script.contains("name of project of"))
        XCTAssertFalse(script.contains("name of area of"))
        XCTAssertTrue(ThingsManager.todosScript(collection: "selected to dos").contains("name of project of"))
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
