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
            ("20270412 15:00", "2027-4-12"), ("2027-04-12 3:00 PM", "2027-4-12"), ("2027-04-12T23:00:00.5+08:00", "2027-4-12"),
            ("2027. 4. 12.", "2027-4-12"), ("12. 04. 2027.", "2027-4-12"),
            ("2027年4月12日", "2027-4-12"), ("2027年4月12日 10:00", "2027-4-12"), ("２０２７－０４－１２", "2027-4-12"),
            ("12.04.2027", "2027-4-12"), ("12. 4. 2027", "2027-4-12"),
            ("13/04/2027", "2027-4-13"), ("04/13/2027", "2027-4-13"), ("04/04/2027", "2027-4-4"),
            ("2028-02-29", "2028-2-29"), (" 2027-04-12 ", "2027-4-12"),
            ("04/12/2027", nil), ("12-04-2027", nil), ("4/12/27", nil), ("12.04.27", nil), ("12/4", nil), ("12.4.", nil),
            ("2027-02-30", nil), ("2027-02-29", nil), ("2027-13-45", nil), ("30/02/2027", nil), ("04.13.2027", nil),
            ("0027-04-12", nil), ("2570-04-12", nil), ("2027", nil), ("04 12 2027", nil),
            ("2027-04-12 to 2027-04-15", nil), ("Monday, 12/04/2027", nil), ("2027-02-30 or so", nil),
            ("2027-04-12 10:00 to 2027-04-15", nil), ("2027-04-12 10:00 or 2027-05-01 10:00", nil), ("2027-04-12 99:99", nil),
            ("2027-04-12 3pm", nil), ("2027-04-12 3:00 PM +08:00", nil), ("20270412T150000", nil), ("202704-12", nil),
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

    // spectra-scenario: explicit-dates / Words in and outside the list / forms in words
    func testWordsAreReadWholeOrRefused() {
        let cases: [(String, String?)] = [
            ("12. April 2027", "2027-4-12"), ("April 12, 2027", "2027-4-12"), ("Apr 12 2027", "2027-4-12"),
            ("12th apr. 2027", "2027-4-12"), ("Monday, April 12, 2027", "2027-4-12"), ("Mon 12 April 2027", "2027-4-12"),
            ("today", "2026-12-24"), ("Tomorrow", "2026-12-25"), ("in 3 days", "2026-12-27"), ("in 1 day", "2026-12-25"),
            ("in 2 weeks", "2027-1-7"),
            // a day that does not exist, or that contradicts itself
            ("February 30, 2027", nil), ("二月三十日", nil), ("2027年二月三十日", nil), ("四月三十一日", nil),
            ("Monday, April 13, 2027", nil),
            // no year
            ("April 12", nil), ("12 April", nil), ("April 12. 2027", nil), ("4月12日", nil), ("Feb 30", nil), ("April 12, 28", nil), ("12. Mai 28", nil),
            // more than one day, or words that are not understood
            ("April 12 or 13, 2027", nil), ("12 or 13 April 2027", nil), ("April 12 to April 15", nil), ("April 12 last year", nil),
            ("四月十二日或十三日", nil), ("去年四月十二日", nil), ("April 12 twenty twenty-eight", nil),
            ("next friday", nil), ("Friday after next", nil), ("tomorrow week", nil), ("not tomorrow", nil), ("5pm", nil),
            ("in 3 days or 4", nil), ("soonish", nil), ("", nil), (#"x" & y"#, nil),
        ]
        for region in Self.regions {
            for (input, expected) in cases {
                let date = AppleScriptDate.parse(input, now: Self.now, timeZone: TimeZone(identifier: "UTC")!, locale: Locale(identifier: region))
                XCTAssertEqual(text(date), expected, "\(input), \(region)")
            }
        }
        XCTAssertEqual(text(AppleScriptDate.parse("today", now: Self.now, timeZone: TimeZone(identifier: "Pacific/Kiritimati")!)), "2026-12-25")
    }

    // spectra-scenario: explicit-dates / A date is read and sent back / every region macOS knows
    func testTheFormTheReadToolsReturnCanBeSentBackInEveryRegion() throws {
        // AppleScript writes `date as string` as the full date and the medium time of the region.
        let zone = TimeZone(identifier: "Asia/Taipei")!
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let formatter = DateFormatter()
        formatter.timeZone = zone
        for parts in [[2027, 4, 12], [2028, 2, 29], [2027, 12, 31]] {
            let day = try XCTUnwrap(calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])))
            for region in Locale.availableIdentifiers {
                formatter.locale = Locale(identifier: region)
                formatter.dateStyle = .full
                formatter.timeStyle = .medium
                let written = formatter.string(from: day)
                // As macOS writes it, and with its spaces typed anew: many regions write a no-break space.
                for input in Set([written, Self.replacingSpaces(in: written, with: " "), Self.replacingSpaces(in: written, with: "\u{A0}")]) {
                    XCTAssertEqual(text(AppleScriptDate.parse(input, timeZone: zone, locale: formatter.locale)),
                                   parts.map(String.init).joined(separator: "-"), "\(input.debugDescription), \(region)")
                }
            }
        }
    }

    // spectra-scenario: explicit-dates / A date is written in another way than the read tools write it / a German Mac
    func testNoOtherFormOfTheRegionIsRead() {
        let zone = TimeZone(identifier: "Europe/Berlin")!
        let cases: [(String, String?)] = [
            ("Montag, 12. April 2027 um 00:00:00", "2027-4-12"),
            ("Montag, 12. April 2027", nil), ("12. März 2027", nil), ("12. Mai 28", nil),
            ("Dienstag, 12. April 2027 um 00:00:00", nil), ("Montag, 12. April 2027 um 00:00:00 oder später", nil),
        ]
        for (input, expected) in cases {
            XCTAssertEqual(text(AppleScriptDate.parse(input, timeZone: zone, locale: Locale(identifier: "de_DE"))), expected, input)
        }
    }

    // spectra-scenario: explicit-dates / Another calendar is chosen for the Mac / every calendar macOS knows
    /// The Chinese, Korean and Vietnamese lunar calendars name a year by its place in a cycle of 60,
    /// so a date they write is another day 60 years later.
    func testWithAnotherCalendarTheDayIsRightOrRefused() throws {
        let zone = TimeZone(identifier: "Asia/Taipei")!
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = zone
        let calendars = ["buddhist", "chinese", "coptic", "dangi", "ethiopic", "ethiopic-amete-alem", "hebrew", "indian", "islamic", "islamic-civil",
                         "islamic-tbla", "islamic-umalqura", "iso8601", "japanese", "persian", "roc", "vietnamese", "bangla", "gujarati", "kannada",
                         "malayalam", "marathi", "odia", "tamil", "telugu", "vikram"]
        let formatter = DateFormatter()
        formatter.timeZone = zone
        for name in calendars {
            for region in ["en_US", "zh_TW", "ko_KR", "th_TH"] {
                let locale = Locale(identifier: "\(region)@calendar=\(name)")
                formatter.locale = locale
                for year in stride(from: 1901, through: 2199, by: 29) {
                    let day = try XCTUnwrap(gregorian.date(from: DateComponents(year: year, month: 1 + year % 12, day: 1 + year % 28)))
                    let expected = "\(year)-\(1 + year % 12)-\(1 + year % 28)"
                    for (date, time) in [(DateFormatter.Style.full, DateFormatter.Style.medium), (.full, .none), (.long, .none)] {
                        formatter.dateStyle = date
                        formatter.timeStyle = time
                        let input = formatter.string(from: day)
                        let read = text(AppleScriptDate.parse(input, timeZone: zone, locale: locale))
                        XCTAssertTrue(read == nil || read == expected, "\(input), \(locale.identifier): \(read ?? "") instead of \(expected)")
                        if ["chinese", "dangi", "vietnamese"].contains(name) { XCTAssertNil(read, "\(input), \(locale.identifier)") }
                    }
                }
            }
        }
    }

    private static func replacingSpaces(in text: String, with space: Unicode.Scalar) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { $0.properties.generalCategory == .spaceSeparator ? space : $0 }))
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

    // spectra-scenario: explicit-dates / Clocks skip midnight on the day / six time zones
    /// `set time of d to 0` goes back to 23:00 of the day before where the clocks skip midnight.
    /// Another process runs the statements, because a time zone holds for a whole process. They
    /// address no application.
    func testADayWithoutMidnightStaysTheDay() throws {
        let days = [("America/Santiago", "2027-09-05"), ("America/Havana", "2026-03-08"), ("Atlantic/Azores", "2027-03-28"),
                    ("Asia/Beirut", "2027-03-28"), ("Africa/Cairo", "2027-04-30"), ("America/Asuncion", "2017-10-01")]
        for (zone, input) in days {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            let date = try XCTUnwrap(AppleScriptDate.parse(input))
            let noon = try XCTUnwrap(calendar.date(from: DateComponents(year: date.year, month: date.month, day: date.day, hour: 12)))
            XCTAssertNotEqual(calendar.component(.hour, from: calendar.startOfDay(for: noon)), 0, "\(zone) has a midnight on \(input)")

            let process = Process(), pipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = ["-e", """
            \(date.statements(settingVariable: "d"))
            return ((year of d) as text) & "-" & ((month of d as integer) as text) & "-" & ((day of d) as text)
            """]
            process.environment = ["TZ": zone]
            process.standardOutput = pipe
            try process.run()
            let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            process.waitUntilExit()
            XCTAssertEqual(output.trimmingCharacters(in: .whitespacesAndNewlines), text(date), "\(zone), \(input)")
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
            set time of \(variable) to 12 * hours
            set day of \(variable) to 1
            set year of \(variable) to 2027
            set month of \(variable) to 4
            set day of \(variable) to \(day)
            set time of \(variable) to 0
            if day of \(variable) is not \(day) then set \(variable) to \(variable) + 12 * hours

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

    // spectra-scenario: explicit-dates / Words in and outside the list / 4000 random texts
    /// Whatever pieces are put together, `update_todo` either sets a day that accounts for every
    /// word and number of the text, or refuses the text before any script runs.
    func testRandomTextIsReadWholeOrRefused() async throws {
        let seed: UInt64 = 7_2027
        var random = SeededGenerator(seed: seed)
        let months = ["january", "february", "march", "april", "may", "june", "july",
                      "august", "september", "october", "november", "december"]
        let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
        let pieces = ["April", "Feb", "May", "Monday,", "Tue", "Friday", "2027", "2028", "12", "13", "30", "4", "02", "28", "2027-04-12", "12.04.2027",
                      "13/04/2027", "20270412", "2月", "30日", "2027年4月12日", "二月", "三十日", "四月十二日", "二〇三〇年", "或", "or", "to", "and", "last year",
                      "next", "in", "3", "days", "weeks", "today", "tomorrow", "10:00", "T10:00:00Z", "AM", "5pm", "th", ",", ".", "-", "/"]
        var accepted = 0
        for round in 0..<4000 {
            // Half of the texts are a date with one piece more or less, so that some are accepted.
            var parts = (0..<Int.random(in: 1...4, using: &random)).map { _ in pieces.randomElement(using: &random)! }
            if round % 2 == 0 {
                parts = [["April", "12,", "2027"], ["12", "April", "2027"], ["Monday,", "April", "12,", "2027"], ["2027-04-12"], ["in", "3", "days"]]
                    .randomElement(using: &random)!
                if Bool.random(using: &random) { parts.insert(pieces.randomElement(using: &random)!, at: Int.random(in: 0...parts.count, using: &random)) }
                if Bool.random(using: &random) { parts.remove(at: Int.random(in: 0..<parts.count, using: &random)) }
            }
            let input = parts.joined(separator: Bool.random(using: &random) ? " " : "")
            let context = "seed \(seed), round \(round): '\(input)'"
            let (manager, recorder) = recording()
            do { try await manager.updateTodo(id: "A1", dueDate: input) } catch {
                XCTAssertEqual(recorder.scripts, [], context)
                continue
            }
            accepted += 1
            let script = try XCTUnwrap(recorder.scripts.first, context)
            func number(_ part: String) throws -> Int {
                let line = try XCTUnwrap(script.components(separatedBy: "\n").last { $0.hasPrefix("set \(part) of dueDateValue to ") }, context)
                return try XCTUnwrap(Int(line.components(separatedBy: " ").last!), context)
            }
            let (year, month, day) = (try number("year"), try number("month"), try number("day"))
            let lower = input.lowercased()
            if lower.wholeMatch(of: #/today|tomorrow|in\s+[0-9]+\s+(day|week)s?/#) != nil { continue }
            // Take the time away; what is left must be this day and nothing else.
            let bare = lower.replacing(#/[t\s][0-9]{1,2}:[0-9]{2}(:[0-9]{2})?\s*(z|[ap]m)?$/#, with: "")
            let words = bare.matches(of: #/\p{L}+/#).map { String($0.output) }
            let date = try XCTUnwrap(Calendar(identifier: .gregorian).date(from: DateComponents(year: year, month: month, day: day, hour: 12)), context)
            let weekday = weekdays[Calendar(identifier: .gregorian).component(.weekday, from: date) - 1]
            let named = words.filter { months[month - 1] == $0 || months[month - 1].prefix(3) == $0 }.count
            XCTAssertTrue(words.allSatisfy { word in
                [months[month - 1], weekday].contains { $0 == word || $0.prefix(3) == word } || ["th", "年", "月", "日"].contains(word)
            }, "\(context) became \(year)-\(month)-\(day)")
            var numbers = bare.matches(of: #/[0-9]+/#).map { String($0.output) }
            if let whole = numbers.first, whole.count == 8 { numbers = [String(whole.prefix(4)), String(whole.dropFirst(4).prefix(2)), String(whole.suffix(2))] }
            XCTAssertEqual(numbers.compactMap(Int.init).sorted(), (named > 0 ? [year, day] : [year, month, day]).sorted(),
                           "\(context) became \(year)-\(month)-\(day)")
        }
        XCTAssertGreaterThan(accepted, 300, "the random texts hardly ever hold a date")
    }

    // spectra-scenario: explicit-dates / A keyword is written loosely / spaces and capitals
    func testKeywordsStillSchedule() async throws {
        let (manager, recorder) = recording()
        for when in ["today", "evening", "Tomorrow", " anytime ", "someday"] {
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
                } catch ThingsError.invalidParameter(let message),
                        ThingsError.creationFailed(.nothing, cause: .invalidParameter(let message)) {
                    XCTAssertTrue(message.contains("YYYY-MM-DD"), message)
                    XCTAssertTrue(message.contains(name.hasSuffix("when") ? "when '" : "due_date '"), message)
                } catch { XCTFail("\(name): \(error)") }
                XCTAssertEqual(recorder.scripts, [], name)
            }
        }
    }

    // spectra-scenario: explicit-dates / One item of a batch has an unreadable date / two items
    func testABatchReportsTheUnreadableDateAndGoesOn() async {
        let (manager, recorder) = recording()
        let result = await manager.createTodosBatch(items: [["name": "a", "due_date": "soonish"], ["name": "b", "due_date": "2027-04-12"]])
        XCTAssertEqual(result.results.map(\.success), [false, true])
        XCTAssertTrue(result.results[0].error?.contains("YYYY-MM-DD") ?? false)
        XCTAssertEqual(recorder.scripts.count, 1)
    }
}
