import XCTest
@testable import CheThingsMCPCore

/// Issue 9: script output used `|||` between fields and `###` between records, so a name, note
/// or tag containing either shifted fields. The stand-in runner returns output built with the
/// shared separators and the parsers must read text containing the old sequences verbatim.
final class OutputSeparatorTests: XCTestCase {

    private static let f = AppleScriptText.fieldSeparator
    private static let r = AppleScriptText.recordSeparator
    private static let tricky = "a|||b###c"

    private func manager(returning output: String) -> ThingsManager {
        ThingsManager(runScript: { _ in output }, openURL: { _ in })
    }

    private static func record(_ fields: [String]) -> String {
        fields.joined(separator: f) + r
    }

    // spectra-scenario: script-text / A text holds the separators of earlier versions / a name with both
    func testTodosKeepNamesNotesAndTagsWithOldSeparators() async throws {
        let output = Self.record(["ID1", Self.tricky, "note " + Self.tricky, "open", "t|||1, t###2",
                                  "", "", "", "Proj|||X", "Area###Y"])
            + Self.record(["ID2", "second", "", "completed", "", "", "", "", "", ""])
        let todos = try await manager(returning: output).getSelectedTodos()
        XCTAssertEqual(todos.count, 2)
        XCTAssertEqual(todos[0].name, Self.tricky)
        XCTAssertEqual(todos[0].notes, "note " + Self.tricky)
        XCTAssertEqual(todos[0].tagNames, ["t|||1", "t###2"])
        XCTAssertEqual(todos[0].projectName, "Proj|||X")
        XCTAssertEqual(todos[0].areaName, "Area###Y")
        XCTAssertEqual(todos[1].name, "second")
    }

    func testProjectsKeepNamesWithOldSeparators() async throws {
        let output = Self.record(["P1", Self.tricky, "", "open", "", "Area|||1", "3"])
        let projects = try await manager(returning: output).getProjects()
        XCTAssertEqual(projects.map(\.name), [Self.tricky])
        XCTAssertEqual(projects.first?.areaName, "Area|||1")
        XCTAssertEqual(projects.first?.todoCount, 3)
    }

    func testAreasAndTagsKeepNamesWithOldSeparators() async throws {
        let areas = try await manager(returning: Self.record(["A1", Self.tricky, "x###y"])).getAreas()
        XCTAssertEqual(areas.map(\.name), [Self.tricky])
        XCTAssertEqual(areas.first?.tagNames, ["x###y"])

        let tags = try await manager(returning: Self.record(["T1", Self.tricky, "Parent|||P"])).getTags()
        XCTAssertEqual(tags.map(\.name), [Self.tricky])
        XCTAssertEqual(tags.first?.parentTagName, "Parent|||P")
    }

    // spectra-scenario: script-text / A record cannot be read / a record with one field too many
    func testARecordWithTheWrongFieldCountFailsTheCall() async {
        // The record is not read with shifted fields, and it is not left out without a word (issue 23).
        let todo = ["ID2", "kept", "", "open", "", "", "", "", "", ""]
        let project = ["P2", "m", "", "open", "", "", "1"], three = ["A2", "m", ""]
        let reads: [(String, [String], (ThingsManager) async throws -> Void)] = [
            ("to-dos", todo, { _ = try await $0.getSelectedTodos() }),
            ("projects", project, { _ = try await $0.getProjects() }),
            ("areas", three, { _ = try await $0.getAreas() }),
            ("tags", three, { _ = try await $0.getTags() }),
        ]
        for (name, good, read) in reads {
            for bad in [good + ["x"], Array(good.dropLast())] {
                let output = Self.record(bad) + Self.record(good)
                await assertScriptError(name) { try await read(self.manager(returning: output)) }
            }
        }
        await assertScriptError("containers") {
            _ = try ThingsManager.parseContainers(Self.record(["project", "Groceries", "T1", "x"]))
        }
    }

    private func assertScriptError(_ name: String, _ call: () async throws -> Void) async {
        do {
            try await call()
            XCTFail("\(name): expected an error")
        } catch {
            guard case ThingsError.scriptError = error else { return XCTFail("\(name): got \(error)") }
        }
    }

    /// The scripts hand over lists; what separates fields and records is not theirs to write (issue 23).
    func testTheReadScriptsReturnListsAndJoinNothing() {
        let scripts = [ThingsManager.tagsScript, ThingsManager.areasScript, ThingsManager.openTodosScript,
                       ThingsManager.todoContainersScript, ThingsManager.selectedTodosScript,
                       ThingsManager.projectIdsScript,
                       ThingsManager.projectsScript(areaRef: nil), ThingsManager.todosScript(collection: "selected to dos")]
        for script in scripts {
            XCTAssertTrue(script.contains("set end of output to {"), script)
            XCTAssertFalse(script.contains(" & ") || script.contains("character id"), script)
            // Nothing to read is an empty list, as the specification says (issue 27).
            XCTAssertFalse(script.contains(#"return ""#), script)
        }
    }
}
