import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 41: `update_tag` looks for the parent tag before it changes the tag, and an error after the first
/// change of a call says so. The generated scripts run without Things 3: handlers in the same script
/// answer in place of the application.
final class ItemChangeTests: XCTestCase {

    private static let id = "ExampleToDoId000000001"
    private static let partly = "A part of the changes may have been made. Check in Things 3."

    /// `parent` is what the question for the parent tag does. The change with the number `failing` ends
    /// with the error `number`.
    private func manager(parent: String = "return \"PARENT\"", failing: Int = 0, number: Int = -10000) -> ThingsManager {
        ThingsManager(runScript: { script in
            let local = script
                .replacingOccurrences(of: #"tell application "Things3""#, with: "tell me")
                .replacing(#/set target(\w+) to (?:tag|to do|project|area) id ".*"/#) { "set target\($0.1) to 1" }
                .replacingOccurrences(of: "id of tag \"Home\"", with: "my parentId()")
                .replacingOccurrences(of: "tag id (my parentId())", with: "(my parentId())")
                .replacing(#/(?:set (?:name|notes|tag names|due date|parent tag) of target\w+ to|schedule target\w+ for) .*/#,
                           with: "my change()")
            guard !local.contains("Things3"), !local.contains("\"Home\""), local.contains("my change()") else {
                throw ThingsError.scriptError("not run, it would address Things 3: \(local)")
            }
            return try await AppleScriptRunner.run("""
            property changes : 0
            on parentId()
            \(parent)
            end parentId
            on change()
            set changes to changes + 1
            if changes is \(failing) then error "It broke." number \(number)
            end change
            \(local)
            """, isThingsInstalled: { true })
        }, openURL: { _ in }, isThingsInstalled: { true })
    }

    /// The text of the error, or "done".
    private func outcome(_ manager: ThingsManager, _ change: Change) async -> String {
        do { try await change(manager); return "done" } catch { return error.localizedDescription }
    }

    private typealias Change = @Sendable (ThingsManager) async throws -> Void

    private static let rename: Change = { try await $0.updateTag(id: id, name: "n", parentTagName: "Home") }

    // spectra-scenario: item-changes / The parent tag is looked for first / answers to the question
    func testAMissingParentTagChangesNothing() async {
        let broken = "AppleScript error: It broke."
        let cases = [
            ("return \"PARENT\"", "done"),
            (#"error "It broke." number -1728"#, "Invalid parameter: Parent tag 'Home' not found. Nothing was changed."),
            (#"error "It broke." number -10000"#, broken),
            (#"error "It broke." number -1712"#, ThingsError.resultUnknown.localizedDescription),
        ]
        for (answer, expected) in cases {
            let ok = await outcome(manager(parent: answer), Self.rename)
            XCTAssertEqual(ok, expected, answer)
        }
        // Had a change come before the question, its error would be the one that is reported.
        let first = await outcome(manager(parent: cases[1].0, failing: 1), Self.rename)
        XCTAssertEqual(first, cases[1].1)
        // With a parent both changes are made: the second one is reached.
        let second = await outcome(manager(failing: 2), Self.rename)
        XCTAssertEqual(second, "\(Self.partly) \(broken)")
    }

    // spectra-scenario: item-changes / A later change fails / each tool
    func testAnErrorAfterTheFirstChangeSaysSo() async {
        let tools: [(name: String, change: Change)] = [
            ("update_tag", Self.rename),
            ("update_todo", { try await $0.updateTodo(id: Self.id, name: "n", notes: "o") }),
            ("update_todo with dates", { try await $0.updateTodo(id: Self.id, dueDate: "2027-04-12", when: "today") }),
            ("update_project", { try await $0.updateProject(id: Self.id, name: "n", notes: "o") }),
            ("update_area", { try await $0.updateArea(id: Self.id, name: "n", tags: ["t"]) }),
        ]
        for (name, change) in tools {
            let all = await outcome(manager(), change)
            XCTAssertEqual(all, "done", name)
            let first = await outcome(manager(failing: 1), change)
            XCTAssertEqual(first, "AppleScript error: It broke.", name)
            let second = await outcome(manager(failing: 2), change)
            XCTAssertEqual(second, "\(Self.partly) AppleScript error: It broke.", name)
            let stopped = await outcome(manager(failing: 2, number: -600), change)
            XCTAssertEqual(stopped, "\(Self.partly) \(ThingsError.thingsNotRunning.localizedDescription)", name)
            let refused = await outcome(manager(failing: 2, number: -1743), change)
            XCTAssertTrue(refused.hasPrefix("\(Self.partly) Not authorized to control Things 3"), "\(name): \(refused)")
            let timeout = await outcome(manager(failing: 2, number: -1712), change)
            XCTAssertEqual(timeout, ThingsError.resultUnknown.localizedDescription, name)
        }
    }

    // spectra-scenario: item-changes / A later change fails / an item of a batch
    func testAnItemOfABatchSaysSo() async {
        let result = await manager(failing: 2).updateTodosBatch(updates: [
            ["id": Self.id, "name": "n", "notes": "o"], ["id": Self.id, "name": "n"],
        ])
        XCTAssertEqual(result.results.map(\.success), [false, true])
        XCTAssertEqual(result.results[0].error, "\(Self.partly) AppleScript error: It broke.")
    }
}
