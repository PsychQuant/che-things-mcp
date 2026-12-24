import Foundation

/// A calendar day read from a `due_date` or `when` argument, and the AppleScript that builds it.
///
/// AppleScript reads `date "2027-04-12"` with the region settings of macOS, so the same text is
/// another day on another Mac (issue 7). The day is therefore handed over as three numbers.
struct AppleScriptDate: Equatable {
    let year: Int
    let month: Int
    let day: Int

    /// Statements that set `variable` to this day at midnight. They address no application, and go
    /// before the `tell` block. The day is 1 while the year and month change: a month without a
    /// 31st would otherwise roll over when today is the 31st. It is noon until the day is set, and
    /// the last line is for the days on which the clocks skip midnight: there AppleScript goes back
    /// to 23:00 of the day before, and 12 hours later is the day again.
    func statements(settingVariable variable: String) -> String {
        """
        set \(variable) to current date
        set time of \(variable) to 12 * hours
        set day of \(variable) to 1
        set year of \(variable) to \(year)
        set month of \(variable) to \(month)
        set day of \(variable) to \(day)
        set time of \(variable) to 0
        if day of \(variable) is not \(day) then set \(variable) to \(variable) + 12 * hours
        """
    }

    // MARK: - Reading

    /// Reads `text`, or throws an error that names `parameter` and the form to use.
    static func required(_ text: String, parameter: String) throws -> AppleScriptDate {
        guard let date = parse(text) else {
            throw ThingsError.invalidParameter(
                "\(parameter) '\(text)' cannot be read as one certain date. Use YYYY-MM-DD, for example 2027-04-12.")
        }
        return date
    }

    /// The day `text` names, or nil. The forms below are a closed list, and each one has to match
    /// the whole text: a reader that looks for a date inside the text (NSDataDetector) drops what
    /// it does not understand and so stores a day nobody wrote (issue 7).
    /// `now`, `timeZone` and `locale` are parameters for tests.
    static func parse(_ text: String, now: Date = Date(), timeZone: TimeZone = .current,
                      locale: Locale = .current) -> AppleScriptDate? {
        let written = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let plain = asciiDigits(written)
        var calendar = Calendar(identifier: .gregorian)  // the calendar of AppleScript dates
        calendar.timeZone = timeZone
        return inDigits(plain) ?? withEnglishMonth(plain) ?? relative(plain, now: now, calendar: calendar)
            ?? inSystemForm(written, calendar: calendar, locale: locale)
    }

    private init?(year: Int?, month: Int?, day: Int?) {
        guard let year, let month, let day, (1900...2200).contains(year),
              DateComponents(year: year, month: month, day: day).isValidDate(in: Calendar(identifier: .gregorian))
        else { return nil }
        self.init(year: year, month: month, day: day)
    }

    private init?(_ date: Date, _ calendar: Calendar) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(year: parts.year, month: parts.month, day: parts.day)
    }

    private init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Full-width and other decimal digits as 0–9, so that every rule below sees them.
    private static func asciiDigits(_ text: String) -> String {
        let halfWidth = text.applyingTransform(.fullwidthToHalfwidth, reverse: false) ?? text
        return String(halfWidth.map { character in
            guard character.unicodeScalars.first?.properties.numericType == .decimal,
                  let value = character.wholeNumberValue else { return character }
            return Character(String(value))
        })
    }

    // MARK: - Forms

    /// Dates in digits, read by the order of the parts and never by region.
    private static func inDigits(_ text: String) -> AppleScriptDate? {
        // 2027-04-12, 2027/4/12, 2027.4.12, 20270412, 2027年4月12日, each also with a time after it (which says nothing about the day)
        let date = text.replacing(
            #/^([0-9]{4}(?:[-/.]?[0-9]{1,2}[-/.]?[0-9]{1,2}|年[0-9]{1,2}月[0-9]{1,2}[日号號]))(?:T|\s+)(?:[01]?[0-9]|2[0-3]):[0-5][0-9](?::[0-5][0-9](?:[.,][0-9]+)?)?(?:\s*(?:[AP]M|Z|[+-][0-9]{2}:?[0-9]{2}))?$/#
                .ignoresCase(), with: { String($0.1) })
        if let m = date.wholeMatch(of: #/([0-9]{4})([-/.])([0-9]{1,2})\2([0-9]{1,2})/#) {
            return AppleScriptDate(year: Int(m.1), month: Int(m.3), day: Int(m.4))
        }
        if let m = date.wholeMatch(of: #/([0-9]{4})([0-9]{2})([0-9]{2})/#)
            ?? date.wholeMatch(of: #/([0-9]{4})\s*年\s*([0-9]{1,2})\s*月\s*([0-9]{1,2})\s*[日号號]/#)
            ?? text.wholeMatch(of: #/([0-9]{4})\s*\.\s*([0-9]{1,2})\s*\.\s*([0-9]{1,2})\s*\.?/#) {
            return AppleScriptDate(year: Int(m.1), month: Int(m.2), day: Int(m.3))
        }
        // 12.04.2027: no region writes the month first with dots.
        if let m = text.wholeMatch(of: #/([0-9]{1,2})\s*\.\s*([0-9]{1,2})\s*\.\s*([0-9]{4})\s*\.?/#) {
            return AppleScriptDate(year: Int(m.3), month: Int(m.2), day: Int(m.1))
        }
        // 04/12/2027 is April in one region and December in another: only one possible day will do.
        if let m = text.wholeMatch(of: #/([0-9]{1,2})([-/])([0-9]{1,2})\2([0-9]{4})/#) {
            let monthFirst = AppleScriptDate(year: Int(m.4), month: Int(m.1), day: Int(m.3))
            let dayFirst = AppleScriptDate(year: Int(m.4), month: Int(m.3), day: Int(m.1))
            if let monthFirst, let dayFirst, monthFirst != dayFirst { return nil }
            return monthFirst ?? dayFirst
        }
        return nil
    }

    private static let months = ["january", "february", "march", "april", "may", "june", "july",
                                 "august", "september", "october", "november", "december"]
    private static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]

    /// 1 for the first of `names`, and so on. A name may be cut to three letters ("sept" too).
    private static func position(of word: Substring, in names: [String]) -> Int? {
        let word = word.lowercased()
        return names.firstIndex { $0 == word || $0.prefix(3) == word || (word == "sept" && $0 == "september") }.map { $0 + 1 }
    }

    /// "April 12, 2027" and "12 April 2027", with or without a weekday, in English in every region.
    private static func withEnglishMonth(_ text: String) -> AppleScriptDate? {
        let weekday, month, day, year: Substring?
        if let m = text.wholeMatch(of: #/(?:([A-Za-z]+)\.?,?\s+)?([A-Za-z]+)\.?\s+([0-9]{1,2})(?:st|nd|rd|th)?(?:,\s*|\s+)([0-9]{4})/#) {
            (weekday, month, day, year) = (m.1, m.2, m.3, m.4)
        } else if let m = text.wholeMatch(of: #/(?:([A-Za-z]+)\.?,?\s+)?([0-9]{1,2})(?:st|nd|rd|th|\.)?\s*([A-Za-z]+)\.?,?\s+([0-9]{4})/#) {
            (weekday, month, day, year) = (m.1, m.3, m.2, m.4)
        } else { return nil }
        guard let month, let day, let year,
              let date = AppleScriptDate(year: Int(year), month: position(of: month, in: months), day: Int(day)) else { return nil }
        guard let weekday else { return date }
        // "Monday, April 13, 2027" names a Tuesday: which of the two was meant is not certain.
        return position(of: weekday, in: weekdays) == date.weekday ? date : nil
    }

    /// 1 for Sunday, as in `Calendar`.
    private var weekday: Int? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: DateComponents(year: year, month: month, day: day)).map { calendar.component(.weekday, from: $0) }
    }

    /// "today", "tomorrow", "in 3 days", "in 2 weeks".
    private static func relative(_ text: String, now: Date, calendar: Calendar) -> AppleScriptDate? {
        let days: Int
        switch text.lowercased() {
        case "today": days = 0
        case "tomorrow": days = 1
        case let text:
            guard let m = text.wholeMatch(of: #/in\s+([0-9]{1,3})\s+(day|week)s?/#), let count = Int(m.1) else { return nil }
            days = m.2 == "week" ? 7 * count : count
        }
        return calendar.date(byAdding: .day, value: days, to: now).flatMap { AppleScriptDate($0, calendar) }
    }

    /// The form in which the read tools return a date on this Mac, so that a date can be read and
    /// sent back: AppleScript writes the full date and the medium time. The text has to be exactly
    /// what macOS writes for the day it was read as; only the kind of space may differ.
    private static func inSystemForm(_ text: String, calendar: Calendar, locale: Locale) -> AppleScriptDate? {
        guard text.contains(where: \.isLetter) else { return nil }
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = calendar.timeZone
        formatter.dateStyle = .full
        formatter.timeStyle = .medium
        // `U`: the calendar names a year by its place in a cycle of 60, so the text fits many years.
        guard !formatter.dateFormat.contains("U") else { return nil }
        let plainText = withPlainSpaces(text)
        // Many regions write no-break spaces, which are lost when the text is typed anew. The
        // formatter reads only the kind of space it writes, so the second one writes plain spaces.
        for (reader, written) in [(formatter, text), (withPlainSpaces(formatter), plainText)] {
            if let date = reader.date(from: written), withPlainSpaces(reader.string(from: date)) == plainText {
                return AppleScriptDate(date, calendar)
            }
        }
        return nil
    }

    private static func withPlainSpaces(_ text: String) -> String {
        String(String.UnicodeScalarView(text.unicodeScalars.map { $0.properties.generalCategory == .spaceSeparator ? " " : $0 }))
    }

    private static func withPlainSpaces(_ formatter: DateFormatter) -> DateFormatter {
        let plain = DateFormatter()
        plain.locale = formatter.locale
        plain.timeZone = formatter.timeZone
        plain.dateFormat = withPlainSpaces(formatter.dateFormat)
        plain.amSymbol = withPlainSpaces(formatter.amSymbol)
        plain.pmSymbol = withPlainSpaces(formatter.pmSymbol)
        plain.weekdaySymbols = formatter.weekdaySymbols.map { withPlainSpaces($0) }
        return plain
    }
}
