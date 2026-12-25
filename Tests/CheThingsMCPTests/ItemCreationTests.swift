import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 38: a to-do or project is not created when its area or list is missing, and an error says
/// what was created. The generated scripts run without Things 3: handlers in the same script answer
/// in place of the application.
final class ItemCreationTests: XCTestCase {

    /// What stands in for Things 3. Each is one line of AppleScript.
    private struct Things: Sendable {
        /// The answer to `id of area "Home"` or `id of list "Home"`.
        var place = "return \"PLACE\""
        /// What `make` does.
        var make = "return {id:\"NEW1\"}"
        /// What the move to the area or list does.
        var move = "return"
        var installed = true
    }

    private final class Log: @unchecked Sendable {
        var asked = 0, creating = 0
    }

    private static let missing = #"error "Can’t get it." number -1728"#

    /// Only a question for `kind`, "area" or "list", is answered.
    private func manager(_ kind: String, _ things: Things, _ log: Log = Log()) -> ThingsManager {
        ThingsManager(runScript: { script in
            if script.contains("make new") { log.creating += 1 } else { log.asked += 1 }
            let local = script
                .replacingOccurrences(of: #"tell application "Things3""#, with: "tell me")
                .replacingOccurrences(of: "id of \(kind) \"Home\"", with: "my place()")
                .replacing(#/make new (?:to do|project) with properties \{.*\}/#, with: "my made()")
                .replacingOccurrences(of: "move newTodo to \(kind) \"Home\"", with: "my moved()")
                .replacingOccurrences(of: "move newProject to \(kind) \"Home\"", with: "my moved()")
            guard !local.contains("Things3"), !local.contains("\"Home\"") else {
                throw ThingsError.scriptError("not run, it would address Things 3: \(local)")
            }
            let handlers = [("place", things.place), ("made", things.make), ("moved", things.move)]
                .map { "on \($0)()\n\($1)\nend \($0)\n" }.joined()
            return try await AppleScriptRunner.run(handlers + local, isThingsInstalled: { things.installed })
        }, openURL: { _ in }, isThingsInstalled: { things.installed })
    }

    private typealias Create = @Sendable (ThingsManager) async throws -> String

    private static let tools: [(name: String, kind: String, create: Create)] = [
        ("add_todo with an area", "area", { try await $0.addTodo(name: "n", areaName: "Home").id }),
        ("add_todo with a list", "list", { try await $0.addTodo(name: "n", listName: "Home").id }),
        ("add_project with an area", "area", { try await $0.addProject(name: "n", areaName: "Home").id }),
    ]

    /// The id, or the text of the error.
    private func outcome(_ create: Create, _ manager: ThingsManager) async -> String {
        do { return try await create(manager) } catch { return error.localizedDescription }
    }

    // spectra-scenario: item-creation / The place is asked for first / an area and a list
    // spectra-scenario: script-turns / A started script gets no answer in time / a question before something is created
    func testNothingIsCreatedWhenThePlaceIsMissingOrTheQuestionFails() async {
        let cases: [(answer: String, expected: @Sendable (String) -> String?)] = [
            ("return \"PLACE\"", { _ in nil }),
            (Self.missing, { "Nothing was created. Invalid parameter: \($0.capitalized) 'Home' not found" }),
            (#"error "x" number -600"#, { _ in "Nothing was created. \(ThingsError.thingsNotRunning.localizedDescription)" }),
            (#"error "x" number -1743"#, { _ in
                "Nothing was created. \(ThingsError.automationNotAuthorized(binaryPath: AutomationSetup.currentBinaryPath()).localizedDescription)"
            }),
            (#"error "x" number -1712"#, { _ in ThingsError.notStarted.localizedDescription }),
        ]
        for (name, kind, create) in Self.tools {
            for (answer, expected) in cases {
                let log = Log()
                let result = await outcome(create, manager(kind, Things(place: answer), log))
                XCTAssertEqual(result, expected(kind) ?? "NEW1", "\(name): \(answer)")
                XCTAssertEqual(log.asked, 1, "\(name): \(answer)")
                XCTAssertEqual(log.creating, expected(kind) == nil ? 1 : 0, "\(name): \(answer)")
            }
        }
    }

    // spectra-scenario: item-creation / Things 3 is not installed / a question and a missing application
    func testAMissingThingsIsNotReportedAsAMissingPlace() async {
        for (name, kind, create) in Self.tools {
            let text = await outcome(create, manager(kind, Things(place: Self.missing, installed: false)))
            XCTAssertEqual(text, "Nothing was created. \(ThingsError.thingsNotInstalled.localizedDescription)", name)
        }
    }

    // spectra-scenario: item-creation / An argument cannot be used / a date and a tag
    func testAnArgumentThatCannotBeUsedCreatesNothing() async {
        let calls: [Create] = [
            { try await $0.addTodo(name: "n", when: "soonish").id },
            { try await $0.addTodo(name: "n", tags: ["a, b"]).id },
            { try await $0.addProject(name: "n", when: "soonish").id },
            { try await $0.addProject(name: "n", tags: ["a, b"]).id },
        ]
        for create in calls {
            let log = Log(), text = await outcome(create, manager("area", Things(), log))
            XCTAssertTrue(text.hasPrefix("Nothing was created. Invalid parameter: "), text)
            XCTAssertEqual(log.creating, 0)
        }
    }

    // spectra-scenario: item-creation / No question is needed / a built-in list
    func testABuiltInListIsNotAskedFor() async throws {
        let recorder = Recorder()
        let manager = ThingsManager(runScript: { recorder.scripts.append($0); return "NEW1" }, openURL: { _ in })
        _ = try await manager.addTodo(name: "n", listName: "Someday")
        _ = try await manager.addTodo(name: "n")
        _ = try await manager.addProject(name: "n")
        XCTAssertEqual(recorder.scripts.filter { $0.contains("make new") }.count, 3)
        XCTAssertEqual(recorder.scripts.count, 3)
    }

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    // spectra-scenario: item-creation / A later step fails / errors after the item was made
    func testAnErrorAfterTheItemWasMadeGivesItsId() async {
        let broken = "AppleScript error: It broke."
        for (name, kind, create) in Self.tools {
            for (number, cause) in [(-1728, broken), (-1743, broken), (-600, ThingsError.thingsNotRunning.localizedDescription)] {
                let text = await outcome(create, manager(kind, Things(move: #"error "It broke." number \#(number)"#)))
                XCTAssertTrue(text.hasPrefix("Created with the id NEW1, but not finished. Do not create it again"), "\(name): \(text)")
                XCTAssertTrue(text.hasSuffix(cause), "\(name): \(text)")
                XCTAssertFalse(text.contains("retry") || text.contains("try again"), "\(name): \(text)")
            }
            let timeout = await outcome(create, manager(kind, Things(move: #"error "x" number -1712"#)))
            XCTAssertEqual(timeout, ThingsError.resultUnknown.localizedDescription, name)
        }
    }

    // spectra-scenario: item-creation / A later step fails / the id cannot be read
    func testAnItemWithoutAReadableIdIsReportedAsCreated() async {
        for (name, kind, create) in Self.tools {
            let text = await outcome(create, manager(kind, Things(make: "return {name:\"n\"}")))
            XCTAssertTrue(text.hasPrefix("Created, but not finished, and its id could not be read. Do not create it again"), "\(name): \(text)")
        }
    }

    // spectra-scenario: item-creation / Making the item fails / errors of make
    func testAnErrorOfMakeDoesNotSayThatNothingWasCreated() async {
        for (name, kind, create) in Self.tools {
            for number in [-1728, -600, -609] {
                let text = await outcome(create, manager(kind, Things(make: #"error "It broke." number \#(number)"#)))
                XCTAssertTrue(text.hasPrefix("It is not known whether the item was created"), "\(name): \(text)")
                XCTAssertFalse(text.contains("retry"), "\(name): \(text)")
            }
            let refused = await outcome(create, manager(kind, Things(make: #"error "x" number -1743"#)))
            XCTAssertTrue(refused.hasPrefix("Nothing was created. Not authorized"), "\(name): \(refused)")
            let missing = await outcome(create, manager(kind, Things(make: #"error "x" number -2741"#, installed: false)))
            XCTAssertEqual(missing, "Nothing was created. \(ThingsError.thingsNotInstalled.localizedDescription)", name)
        }
    }

    // spectra-scenario: item-creation / Items of a batch fail in different ways / five items
    func testEachItemOfABatchSaysWhatWasCreated() async throws {
        let answers = Answers(["not_found", "NEW1", "PLACE", "NEW2\u{1F}It broke.\u{1F}-1728\u{1E}"])
        let manager = ThingsManager(runScript: { _ in answers.next() }, openURL: { _ in }, isThingsInstalled: { true })
        let result = await manager.createTodosBatch(items: [
            ["name": "a", "area": "Gone"], ["name": "b"], ["name": "c", "area": "Home"], ["name": "d", "due_date": "soonish"], [:],
        ])
        XCTAssertEqual(result.results.map(\.success), [false, true, false, false, false])
        XCTAssertEqual(result.results.map(\.id), [nil, "NEW1", "NEW2", nil, nil])
        let errors = result.results.map { $0.error ?? "" }
        XCTAssertEqual(errors[0], "Nothing was created. Invalid parameter: Area 'Gone' not found")
        XCTAssertTrue(errors[2].hasPrefix("Created with the id NEW2, but not finished."), errors[2])
        XCTAssertTrue(errors[3].hasPrefix("Nothing was created. Invalid parameter: "), errors[3])
        XCTAssertEqual(errors[4], "Nothing was created. Invalid parameter: name is required at index 4")
        XCTAssertEqual([result.succeeded, result.failed], [1, 4])
    }

    private final class Answers: @unchecked Sendable {
        private var left: [String]
        init(_ answers: [String]) { left = answers }
        func next() -> String { left.removeFirst() }
    }
}
