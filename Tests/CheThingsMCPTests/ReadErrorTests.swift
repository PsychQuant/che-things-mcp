import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 39: Things 3 not answering is an error, not an empty project, area or parent tag. The generated
/// scripts run without Things 3: a fixed value or a handler stands in for each of their questions.
final class ReadErrorTests: XCTestCase {

    private typealias Read = @Sendable (ThingsManager) async throws -> String

    /// One question that may find nothing.
    private struct Question {
        let name: String
        let read: Read
        /// How the script asks it, and what the questions next to it answer meanwhile.
        let asks: String
        var others: [(String, String)] = []
        /// What the tool returns when the question finds nothing.
        let empty: String
    }

    private static let today: Read = { try await $0.getToday().map { "\($0.id) \($0.projectName ?? "-") \($0.areaName ?? "-")" }.joined(separator: ",") }
    private static let selection: Read = { try await $0.getSelectedTodos().map { "\($0.id) \($0.projectName ?? "-") \($0.areaName ?? "-")" }.joined(separator: ",") }
    private static let projects: Read = { try await $0.getProjects().map { "\($0.id) \($0.areaName ?? "-")" }.joined(separator: ",") }
    private static let inArea: Read = { try await $0.getProjectsInArea(areaName: "A").map { "\($0.id) \($0.areaName ?? "-")" }.joined(separator: ",") }
    private static let tags: Read = { try await $0.getTags().map { "\($0.id) \($0.parentTagName ?? "-")" }.joined(separator: ",") }

    private static let list = #"to dos of list id "TMTodayListSource""#

    private static let questions: [Question] = [
        .init(name: "projects of a list", read: today, asks: "name of project of \(list)", empty: "T1 P A,T2 P A"),
        .init(name: "areas of a list", read: today, asks: "name of area of \(list)", empty: "T1 P A,T2 P A"),
        .init(name: "project of a to-do", read: today, asks: "name of project of t\n",
              others: [("name of project of \(list)", "{}")], empty: "T1 - A,T2 - A"),
        .init(name: "area of a to-do", read: today, asks: "name of area of t\n",
              others: [("name of area of \(list)", "{}")], empty: "T1 P -,T2 P -"),
        .init(name: "project of a selected to-do", read: selection, asks: "name of project of t\n", empty: "T1 - A,T2 - A"),
        .init(name: "area of a selected to-do", read: selection, asks: "name of area of t\n", empty: "T1 P -,T2 P -"),
        .init(name: "number of projects with an area", read: projects, asks: "count of (area of projects)", empty: "P1 A"),
        .init(name: "area of a project", read: projects, asks: "area of project id (item i of allIds)",
              others: [("id of to dos of areas", "{{}}")], empty: "P1 -"),
        .init(name: "number of projects with an area, for one area", read: inArea, asks: "count of (area of projects)", empty: "P1 A"),
        .init(name: "area of a project, for one area", read: inArea, asks: "area of project id (item i of allIds)",
              others: [("id of to dos of areas", "{{}}")], empty: ""),
        .init(name: "parents of the tags", read: tags, asks: "name of parent tag of tags", empty: "G1 G"),
        .init(name: "parent of a tag", read: tags, asks: "name of parent tag of t\n",
              others: [("name of parent tag of tags", "{}")], empty: "G1 -"),
    ]

    /// Every question of the scripts with its answer. A longer question comes before one that it holds.
    private static let answers: [(String, String)] = [
        ("name of project of \(list)", #"{"P", "P"}"#), ("name of area of \(list)", #"{"A", "A"}"#),
        ("count of \(list)", "2"), ("tag names of \(list)", #"{"", ""}"#), ("id of \(list)", #"{"T1", "T2"}"#),
        ("name of \(list)", #"{"n", "n"}"#), ("notes of \(list)", #"{"", ""}"#), ("status of \(list)", #"{"open", "open"}"#),
        ("due date of \(list)", "{missing value, missing value}"), ("activation date of \(list)", "{missing value, missing value}"),
        ("completion date of \(list)", "{missing value, missing value}"), (list, #"{"T1", "T2"}"#),
        ("{id of t, name of t, notes of t, status of t, tag names of t}", #"{t, "n", "", "open", ""}"#),
        ("selected to dos", #"{"T1", "T2"}"#), ("due date of t\n", "missing value\n"),
        ("activation date of t\n", "missing value\n"), ("completion date of t\n", "missing value\n"),
        ("name of project of t\n", "\"P\"\n"), ("name of area of t\n", "\"A\"\n"),
        ("count of (area of projects)", "1"), ("area of project id (item i of allIds)", #"{id:"A1", name:"A"}"#),
        ("id of to dos of projects", "{{}}"), ("id of projects", #"{"P1"}"#), ("tag names of projects", #"{""}"#),
        ("name of projects", #"{"p"}"#), ("notes of projects", #"{""}"#), ("status of projects", #"{"open"}"#),
        (#"id of area "A""#, "\"A1\""), ("id of to dos of areas", #"{{"P1"}}"#), ("id of areas", #"{"A1"}"#), ("name of areas", #"{"A"}"#),
        ("name of parent tag of tags", #"{"G"}"#), ("name of parent tag of t\n", "\"G\"\n"),
        ("tag id (contents of tagId)", "tagId"), ("id of tags", #"{"G1"}"#), ("name of tags", #"{"g"}"#), ("name of t\n", "\"g\"\n"),
    ]

    /// The result of the tool, or the text of its error, when `question` gets `answer`.
    private func result(_ question: Question, _ answer: String) async -> String {
        let manager = ThingsManager(runScript: { script in
            XCTAssertTrue(script.contains(question.asks), "\(question.name) is not asked")
            var local = script.replacingOccurrences(of: #"tell application "Things3""#, with: "tell me")
                .replacingOccurrences(of: question.asks, with: "my asked()\n")
            for (asks, value) in question.others + Self.answers { local = local.replacingOccurrences(of: asks, with: value) }
            guard !local.contains("Things3") else { throw ThingsError.scriptError("not run, it would address Things 3") }
            return try await AppleScriptRunner.run("on asked()\n\(answer)\nend asked\n" + local, isThingsInstalled: { true })
        }, openURL: { _ in })
        do { return try await question.read(manager) } catch { return error.localizedDescription }
    }

    // spectra-scenario: read-errors / Things 3 does not answer a question / each question and each number
    func testAnErrorThatIsNotAboutTheItemIsReported() async {
        let reported: [(Int, ThingsError)] = [
            (-1712, .resultUnknown), (-600, .thingsNotRunning), (-609, .scriptError("It broke.")),
            (-1743, .automationNotAuthorized(binaryPath: AutomationSetup.currentBinaryPath())),
        ]
        for question in Self.questions {
            for (number, expected) in reported {
                let text = await result(question, #"error "It broke." number \#(number)"#)
                XCTAssertEqual(text, expected.localizedDescription, "\(question.name): \(number)")
            }
        }
    }

    // spectra-scenario: read-errors / The question finds nothing / each question
    func testEveryOtherErrorCountsAsEmpty() async {
        for question in Self.questions {
            for number in [-1728, -1700, -10000] {
                let text = await result(question, #"error "x" number \#(number)"#)
                XCTAssertEqual(text, question.empty, "\(question.name): \(number)")
            }
        }
    }
}
