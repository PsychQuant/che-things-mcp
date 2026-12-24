import Foundation
import XCTest
@testable import CheThingsMCPCore

/// Issue 7: an explicit date is the same day whatever the region and time zone of the Mac, and
/// input whose day is not certain is refused before any script runs.
final class AppleScriptDateTests: XCTestCase {

    private static let regions = ["en_US", "en_GB", "de_DE", "zh_TW", "ja_JP@calendar=japanese", "th_TH@calendar=buddhist"]
    private static let zones = ["Asia/Taipei", "America/Los_Angeles", "Pacific/Kiritimati", "UTC"]
        .map { TimeZone(identifier: $0)! }

    /// Noon on 24 December 2026, UTC.
    private static let now = Date(timeIntervalSince1970: 1_798_113_600)

    private func text(_ date: AppleScriptDate?) -> String? {
        date.map { "\($0.year)-\($0.month)-\($0.day)" }
    }

    // spectra-scenario: explicit-dates / Digits in different forms / forms in digits
    func testDigitsHaveOneReadingInEveryRegion() {
        let cases: [(String, String?)] = [
            ("2027-04-12", "2027-4-12"), ("2027/4/2", "2027-4-2"), ("2027.04.12", "2027-4-12"),
            ("20270412", "2027-4-12"), ("2027-04-12T23:00:00Z", "2027-4-12"), ("2027-04-12 00:30", "2027-4-12"),
            ("2027年4月12日", "2027-4-12"), ("２０２７－０４－１２", "2027-4-12"),
            ("12.04.2027", "2027-4-12"), ("12. 4. 2027", "2027-4-12"),
            ("13/04/2027", "2027-4-13"), ("04/13/2027", "2027-4-13"), ("04/04/2027", "2027-4-4"),
            ("2028-02-29", "2028-2-29"), (" 2027-04-12 ", "2027-4-12"),
            ("04/12/2027", nil), ("12-04-2027", nil), ("4/12/27", nil), ("12.04.27", nil), ("12/4", nil), ("12.4.", nil),
            ("2027-02-30", nil), ("2027-02-29", nil), ("2027-13-45", nil), ("30/02/2027", nil), ("04.13.2027", nil),
            ("0027-04-12", nil), ("2570-04-12", nil), ("2027", nil), ("04 12 2027", nil),
            ("2027-04-12 to 2027-04-15", nil), ("Monday, 12/04/2027", nil), ("2027-02-30 or so", nil),
        ]
        for region in Self.regions {
            for zone in Self.zones {
                for (input, expected) in cases {
                    let date = AppleScriptDate.parse(input, now: Self.now, timeZone: zone, locale: Locale(identifier: region))
                    XCTAssertEqual(text(date), expected, "\(input), \(region), \(zone.identifier)")
                }
            }
        }
    }

    // spectra-scenario: explicit-dates / Words with and without numbers / forms in words
    func testWordsKeepTheNumbersThatWereWritten() {
        let cases: [(String, String?)] = [
            ("12. April 2027", "2027-4-12"), ("April 12, 2027", "2027-4-12"), ("Apr 12 2027", "2027-4-12"),
            ("Monday, April 12, 2027", "2027-4-12"), ("April 12th, 2027 at 17:00", "2027-4-12"),
            ("February 30, 2027", nil), ("Feb 30", nil), ("2月30日", nil), ("April 12 and April 20", nil),
            ("April 12 to April 15", nil), ("soonish", nil), ("", nil), (#"x" & y"#, nil),
        ]
        for region in Self.regions {
            for (input, expected) in cases {
                let date = AppleScriptDate.parse(input, locale: Locale(identifier: region))
                XCTAssertEqual(text(date), expected, "\(input), \(region)")
            }
        }
        // The form in which the read tools return a date can be sent back.
        for (input, region) in [("Monday, April 12, 2027 at 12:00:00\u{202F}AM", "en_US"), ("Monday, 12. April 2027 at 00:00:00", "en_DE"),
                                ("2027年4月12日 星期一 凌晨12:00:00", "zh_TW"), ("Monday, 12 April 2027 at 00:00:00", "en_GB")] {
            XCTAssertEqual(text(AppleScriptDate.parse(input, locale: Locale(identifier: region))), "2027-4-12", input)
        }
        // A month name that only the region of the user knows.
        XCTAssertEqual(text(AppleScriptDate.parse("12. März 2027", locale: Locale(identifier: "de_DE"))), "2027-3-12")
    }

    /// On 31 January, 30 days later is 2 March, which is also what 30 February rolls over to.
    func testADayThatDoesNotExistIsNotReadAsAnOffset() {
        let now = Date(timeIntervalSince1970: 1_801_396_800)  // 31 January 2027, noon UTC
        for input in ["Feb 30", "30 February", "2月30日"] {
            XCTAssertNil(AppleScriptDate.parse(input, now: now, timeZone: TimeZone(identifier: "UTC")!), input)
        }
    }

    func testRelativeDaysCountFromToday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        for (input, days) in [("today", 0), ("Tomorrow", 1), ("tomorrow at 17:00", 1), ("in 3 days", 3), ("in 2 weeks", 14)] {
            let target = try XCTUnwrap(calendar.date(byAdding: .day, value: days, to: Date()))
            let parts = calendar.dateComponents([.year, .month, .day], from: target)
            XCTAssertEqual(text(AppleScriptDate.parse(input)), "\(parts.year!)-\(parts.month!)-\(parts.day!)", input)
        }
        XCTAssertEqual(text(AppleScriptDate.parse("tomorrow", now: Self.now, timeZone: TimeZone(identifier: "UTC")!)), "2026-12-25")
        XCTAssertEqual(text(AppleScriptDate.parse("today", now: Self.now, timeZone: TimeZone(identifier: "Pacific/Kiritimati")!)), "2026-12-25")
    }

    /// AppleScript itself builds the day from the statements. They address no application.
    func testAppleScriptBuildsTheSameDayFromTheStatements() async throws {
        for input in ["2027-04-12", "2027-02-28", "2028-02-29", "2027-01-31", "2027-12-31"] {
            let date = try XCTUnwrap(AppleScriptDate.parse(input))
            let output = try await AppleScriptRunner.run("""
            \(date.statements(settingVariable: "d"))
            return ((year of d) as text) & "-" & ((month of d as integer) as text) & "-" & ((day of d) as text) & " " & ((time of d) as text)
            """)
            XCTAssertEqual(output, "\(text(date)!) 0", input)
        }
    }

    // MARK: - Tools

    private final class Recorder: @unchecked Sendable { var scripts: [String] = [] }

    private func recording() -> (ThingsManager, Recorder) {
        let recorder = Recorder()
        return (ThingsManager(runScript: { recorder.scripts.append($0); return "found" }, openURL: { _ in }), recorder)
    }

    // spectra-scenario: explicit-dates / A to-do gets an explicit date / the script for 2027-04-12
    func testTheScriptSetsNumbersAndHoldsNoDateText() async throws {
        let (manager, recorder) = recording()
        try await manager.updateTodo(id: "A1", dueDate: "2027-04-12", when: "2027-04-05")
        _ = try await manager.addTodo(name: "n", dueDate: "2027-04-12", when: "2027-04-05")
        _ = try await manager.addProject(name: "n", when: "2027-04-05")
        func date(_ variable: String, _ day: Int) -> String {
            """
            set \(variable) to current date
            set day of \(variable) to 1
            set year of \(variable) to 2027
            set month of \(variable) to 4
            set day of \(variable) to \(day)
            set time of \(variable) to 0

            """
        }
        XCTAssertEqual(recorder.scripts.count, 3)
        for (script, item) in zip(recorder.scripts, ["targetTodo", "newTodo", "newProject"]) {
            let parts = script.components(separatedBy: "tell application \"Things3\"")
            XCTAssertEqual(parts.count, 2)
            XCTAssertTrue(parts[0].contains(date("whenDateValue", 5)), script)
            XCTAssertTrue(parts[1].contains("schedule \(item) for whenDateValue"), script)
            XCTAssertFalse(script.contains("date \""), script)
            guard item != "newProject" else { continue }
            XCTAssertTrue(parts[0].contains(date("dueDateValue", 12)), script)
            XCTAssertTrue(parts[1].contains("set due date of \(item) to dueDateValue"), script)
        }
    }

    func testKeywordsStillSchedule() async throws {
        let (manager, recorder) = recording()
        for when in ["today", "evening", "Tomorrow", "anytime", "someday"] {
            try await manager.updateTodo(id: "A1", when: when)
        }
        let expected = ["schedule targetTodo for (current date)", "schedule targetTodo for (current date)",
                        "schedule targetTodo for ((current date) + 1 * days)",
                        "move targetTodo to list id \"TMNextListSource\"", "move targetTodo to list id \"TMSomedayListSource\""]
        XCTAssertEqual(recorder.scripts.count, expected.count)
        for (script, statement) in zip(recorder.scripts, expected) {
            XCTAssertTrue(script.hasPrefix("tell application"), script)
            XCTAssertTrue(script.contains(statement), script)
        }
    }

    // spectra-scenario: explicit-dates / The value cannot be read / text and an empty string
    func testUnreadableDatesAreRefusedBeforeAnyScriptRuns() async {
        let calls: [(String, (ThingsManager, String) async throws -> Void)] = [
            ("add_todo due_date", { _ = try await $0.addTodo(name: "n", dueDate: $1, projectName: "p") }),
            ("add_todo when", { _ = try await $0.addTodo(name: "n", projectName: "p", when: $1) }),
            ("add_project when", { _ = try await $0.addProject(name: "n", when: $1) }),
            ("update_todo due_date", { try await $0.updateTodo(id: "A1", name: "n", dueDate: $1) }),
            ("update_todo when", { try await $0.updateTodo(id: "A1", name: "n", when: $1) }),
        ]
        for (name, call) in calls {
            for value in ["soonish", "", #"x" & y"#, "04/12/2027"] {
                let (manager, recorder) = recording()
                do {
                    try await call(manager, value)
                    XCTFail("\(name) accepted '\(value)'")
                } catch ThingsError.invalidParameter(let message) {
                    XCTAssertTrue(message.contains("YYYY-MM-DD"), message)
                    XCTAssertTrue(message.contains(name.hasSuffix("when") ? "when '" : "due_date '"), message)
                } catch { XCTFail("\(name): \(error)") }
                XCTAssertEqual(recorder.scripts, [], name)
            }
        }
    }

    func testABatchReportsTheUnreadableDateAndGoesOn() async {
        let (manager, recorder) = recording()
        let result = await manager.createTodosBatch(items: [["name": "a", "due_date": "soonish"], ["name": "b", "due_date": "2027-04-12"]])
        XCTAssertEqual(result.results.map(\.success), [false, true])
        XCTAssertTrue(result.results[0].error?.contains("YYYY-MM-DD") ?? false)
        XCTAssertEqual(recorder.scripts.count, 1)
    }
}
