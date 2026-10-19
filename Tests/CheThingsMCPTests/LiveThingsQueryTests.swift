import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Equivalence checks against a running Things 3. Skipped unless `CHE_THINGS_LIVE=1`,
/// because they read the user's real data and need the Automation permission.
///
/// Each test runs the production script and a reference script — the version these tools used
/// before issue 5 (tags, areas) or issue 6 (projects, to-dos) — and requires byte-identical
/// output. The reference is the old behavior, so a bulk rewrite that changes order, separators or
/// the handling of missing values fails here. The two differences issue 6 accepts are applied to
/// the reference explicitly, so any other difference still fails.
final class LiveThingsQueryTests: XCTestCase {

    override func setUpWithError() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["CHE_THINGS_LIVE"] == "1",
                          "set CHE_THINGS_LIVE=1 with Things 3 running to run live checks")
    }

    private static let perItemTags = """
    tell application "Things3"
        set output to ""
        repeat with t in tags
            set tagId to id of t
            set tagName to name of t
            set parentName to ""
            try
                set parentName to name of parent tag of t
            end try
            set output to output & tagId & \(AppleScriptText.fieldSeparatorExpression) & tagName & \(AppleScriptText.fieldSeparatorExpression) & parentName & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    private static let perItemAreas = """
    tell application "Things3"
        set output to ""
        repeat with a in areas
            set areaId to id of a
            set areaName to name of a
            set areaTags to tag names of a
            set output to output & areaId & \(AppleScriptText.fieldSeparatorExpression) & areaName & \(AppleScriptText.fieldSeparatorExpression) & areaTags & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    func testTagsScriptMatchesThePerItemReference() async throws {
        let reference = try await AppleScriptRunner.run(Self.perItemTags)
        let production = try await AppleScriptRunner.run(ThingsManager.tagsScript)
        XCTAssertEqual(production, reference)
        // The bulk `name of parent tag of tags` read is the risky part; without a tag that has a
        // parent, the check above passes without exercising it.
        let parentFields = reference.components(separatedBy: AppleScriptText.recordSeparator).compactMap { row -> String? in
            let fields = row.components(separatedBy: AppleScriptText.fieldSeparator)
            return fields.count == 3 ? fields[2] : nil
        }
        XCTAssertTrue(parentFields.contains { !$0.isEmpty },
                      "no tag with a parent in Things 3 — add one (a tag nested under another) so the parent column is exercised")
    }

    func testAreasScriptMatchesThePerItemReference() async throws {
        let reference = try await AppleScriptRunner.run(Self.perItemAreas)
        let production = try await AppleScriptRunner.run(ThingsManager.areasScript)
        XCTAssertFalse(reference.isEmpty, "no areas to compare")
        XCTAssertEqual(production, reference)
    }

    // MARK: - Issue 6

    private static let perItemProjects = """
    tell application "Things3"
        set output to ""
        repeat with p in projects
            set projId to id of p
            set projName to name of p
            set projNotes to notes of p
            set projStatus to status of p
            set projTags to tag names of p
            set projArea to ""
            try
                set projArea to name of area of p
            end try
            set projTodoCount to count of to dos of p
            set output to output & projId & \(AppleScriptText.fieldSeparatorExpression) & projName & \(AppleScriptText.fieldSeparatorExpression) & projNotes & \(AppleScriptText.fieldSeparatorExpression) & projStatus & \(AppleScriptText.fieldSeparatorExpression) & projTags & \(AppleScriptText.fieldSeparatorExpression) & projArea & \(AppleScriptText.fieldSeparatorExpression) & projTodoCount & \(AppleScriptText.recordSeparatorExpression)
        end repeat
        return output
    end tell
    """

    private static func perItemTodos(_ collection: String) -> String {
        """
        tell application "Things3"
            set output to ""
            repeat with t in \(collection)
                set todoDueDate to ""
                try
                    set todoDueDate to due date of t as string
                end try
                set todoScheduledDate to ""
                try
                    set todoScheduledDate to activation date of t as string
                end try
                set todoCompletionDate to ""
                try
                    set todoCompletionDate to completion date of t as string
                end try
                set todoProject to ""
                try
                    set todoProject to name of project of t
                end try
                set todoArea to ""
                try
                    set todoArea to name of area of t
                end try
                set output to output & (id of t) & \(AppleScriptText.fieldSeparatorExpression) & (name of t) & \(AppleScriptText.fieldSeparatorExpression) & (notes of t) & \(AppleScriptText.fieldSeparatorExpression) & (status of t) & \(AppleScriptText.fieldSeparatorExpression) & (tag names of t) & \(AppleScriptText.fieldSeparatorExpression) & todoDueDate & \(AppleScriptText.fieldSeparatorExpression) & todoScheduledDate & \(AppleScriptText.fieldSeparatorExpression) & todoCompletionDate & \(AppleScriptText.fieldSeparatorExpression) & todoProject & \(AppleScriptText.fieldSeparatorExpression) & todoArea & \(AppleScriptText.recordSeparatorExpression)
            end repeat
            return output
        end tell
        """
    }

    /// The open-to-do script `search_todos` used before issue 6, taken unchanged from that version.
    private static let openTodosBefore6 = """
    tell application "Things3"
        set todoCount to count of (to dos whose status is open)
        if todoCount = 0 then return ""

        -- Batch fetch all properties for open todos
        set allIds to id of (to dos whose status is open)
        set allNames to name of (to dos whose status is open)
        set allNotes to notes of (to dos whose status is open)
        set allStatuses to status of (to dos whose status is open)
        set allTags to tag names of (to dos whose status is open)
        set allDueDates to due date of (to dos whose status is open)
        set allScheduledDates to activation date of (to dos whose status is open)
        set allCompletionDates to completion date of (to dos whose status is open)

        -- project/area need fallback due to potential errors
        set allProjects to {}
        set allAreas to {}
        set todoItems to (to dos whose status is open)
        repeat with t in todoItems
            set projStr to ""
            try
                set projStr to name of project of t
            end try
            set end of allProjects to projStr

            set areaStr to ""
            try
                set areaStr to name of area of t
            end try
            set end of allAreas to areaStr
        end repeat

        -- Build output (only string concatenation, no Apple Events)
        set output to ""
        repeat with i from 1 to todoCount
            set dueStr to ""
            if item i of allDueDates is not missing value then
                set dueStr to (item i of allDueDates) as string
            end if

            set schedStr to ""
            if item i of allScheduledDates is not missing value then
                set schedStr to (item i of allScheduledDates) as string
            end if

            set compStr to ""
            if item i of allCompletionDates is not missing value then
                set compStr to (item i of allCompletionDates) as string
            end if

            set projStr to ""
            if item i of allProjects is not missing value then
                set projStr to item i of allProjects as string
            end if

            set areaStr to ""
            if item i of allAreas is not missing value then
                set areaStr to item i of allAreas as string
            end if

            set output to output & (item i of allIds) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNames) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allNotes) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allStatuses) & \(AppleScriptText.fieldSeparatorExpression) & (item i of allTags) & \(AppleScriptText.fieldSeparatorExpression) & dueStr & \(AppleScriptText.fieldSeparatorExpression) & schedStr & \(AppleScriptText.fieldSeparatorExpression) & compStr & \(AppleScriptText.fieldSeparatorExpression) & projStr & \(AppleScriptText.fieldSeparatorExpression) & areaStr & \(AppleScriptText.recordSeparatorExpression)
        end repeat

        return output
    end tell
    """

    private static func records(_ output: String) -> [[String]] {
        output.components(separatedBy: AppleScriptText.recordSeparator).filter { !$0.isEmpty }
            .map { $0.components(separatedBy: AppleScriptText.fieldSeparator) }
    }

    func testProjectsScriptMatchesThePerItemReference() async throws {
        let reference = try await AppleScriptRunner.run(Self.perItemProjects)
        XCTAssertFalse(reference.isEmpty, "no projects to compare")
        let production = try await AppleScriptRunner.run(ThingsManager.projectsScript(areaRef: nil))
        XCTAssertEqual(production, reference)
        let withArea = Self.records(reference).filter { $0.count == 7 && !$0[5].isEmpty }
        let withoutArea = Self.records(reference).filter { $0.count == 7 && $0[5].isEmpty }
        XCTAssertFalse(withArea.isEmpty || withoutArea.isEmpty,
                       "need projects both with and without an area so the area column is exercised")
    }

    func testProjectsInEachAreaAreTheProjectsWithThatArea() async throws {
        let all = Self.records(try await AppleScriptRunner.run(ThingsManager.projectsScript(areaRef: nil)))
        let areas = Self.records(try await AppleScriptRunner.run(ThingsManager.areasScript))
        XCTAssertFalse(areas.isEmpty, "no areas to compare")
        for area in areas {
            let inArea = Self.records(try await AppleScriptRunner.run(
                ThingsManager.projectsScript(areaRef: "area id \"\(try AppleScriptText.validatedID(area[0]))\"")))
            XCTAssertEqual(inArea, all.filter { $0[5] == area[1] }, "area \(area[0])")
        }
    }

    func testToDosOfAProjectMatchThePerItemReferenceApartFromMissingDates() async throws {
        let projects = Self.records(try await AppleScriptRunner.run(ThingsManager.projectsScript(areaRef: nil)))
        let busiest = try XCTUnwrap(projects.max { (Int($0[6]) ?? 0) < (Int($1[6]) ?? 0) }, "no projects")
        let collection = "to dos of project id \"\(try AppleScriptText.validatedID(busiest[0]))\""
        // The per-item reference coerced `missing value` to the text "missing value"; issue 6 returns "".
        let reference = Self.records(try await AppleScriptRunner.run(Self.perItemTodos(collection)))
            .map { $0.enumerated().map { (5...7).contains($0.offset) && $0.element == "missing value" ? "" : $0.element } }
        XCTAssertFalse(reference.isEmpty, "the busiest project has no to-dos")
        let production = Self.records(try await AppleScriptRunner.run(ThingsManager.todosScript(collection: collection)))
        XCTAssertEqual(production, reference)
    }

    func testOpenToDosMatchTheReferenceApartFromTagOrder() async throws {
        // `properties` lists a to-do's tags in a different order from `tag names of`; the tags
        // themselves must match. The reference takes about 100 s on a few hundred open to-dos.
        func normalised(_ rows: [[String]]) -> [[String]] {
            rows.map { row in row.enumerated().map {
                $0.offset == 4 ? $0.element.components(separatedBy: ", ").sorted().joined(separator: ", ") : $0.element } }
        }
        let reference = Self.records(try await AppleScriptRunner.run(Self.openTodosBefore6))
        XCTAssertFalse(reference.isEmpty, "no open to-dos to compare")
        let containers = ThingsManager.parseContainers(try await AppleScriptRunner.run(ThingsManager.todoContainersScript))
        let production = Self.records(try await AppleScriptRunner.run(ThingsManager.openTodosScript)).map { row in
            Array(row.prefix(8)) + [containers.project[row[0]] ?? "", containers.area[row[0]] ?? ""]
        }
        XCTAssertEqual(normalised(production), normalised(reference))
    }
}
