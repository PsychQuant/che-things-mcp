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
    /// 31st would otherwise roll over when today is the 31st.
    func statements(settingVariable variable: String) -> String {
        """
        set \(variable) to current date
        set day of \(variable) to 1
        set year of \(variable) to \(year)
        set month of \(variable) to \(month)
        set day of \(variable) to \(day)
        set time of \(variable) to 0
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

    /// The day `text` names, or nil when it names none or could mean more than one. A date in
    /// digits is read by fixed rules, never by region; only words depend on the languages macOS
    /// can read. `now`, `timeZone` and `locale` are parameters for tests.
    static func parse(_ text: String, now: Date = Date(), timeZone: TimeZone = .current,
                      locale: Locale = .current) -> AppleScriptDate? {
        let text = asciiDigits(text).trimmingCharacters(in: .whitespacesAndNewlines)
        var calendar = Calendar(identifier: .gregorian)  // the calendar of AppleScript dates
        calendar.timeZone = timeZone

        switch text.lowercased() {
        case "today": return AppleScriptDate(now, calendar)
        case "tomorrow": return calendar.date(byAdding: .day, value: 1, to: now).flatMap { AppleScriptDate($0, calendar) }
        default: break
        }
        switch numeric(text) {
        case .day(let date): return date
        case .noCertainDay: return nil
        case .notInDigits: return words(text, now: now, calendar: calendar, locale: locale)
        }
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

    private enum NumericReading {
        case day(AppleScriptDate)
        /// Written in digits, but names no day that exists, or could mean two.
        case noCertainDay
        case notInDigits

        init(_ date: AppleScriptDate?) { self = date.map(Self.day) ?? .noCertainDay }
    }

    private static func numeric(_ text: String) -> NumericReading {
        // 2027-04-12, 2027/4/12, 2027.4.12, each also with a time after it; 20270412; 2027年4月12日
        if let m = text.wholeMatch(of: #/([0-9]{4})([-/.])([0-9]{1,2})\2([0-9]{1,2})(?:[T @]\s*[0-9]{1,2}:[0-9]{2}.*)?/#) {
            return NumericReading(AppleScriptDate(year: Int(m.1), month: Int(m.3), day: Int(m.4)))
        }
        if let m = text.wholeMatch(of: #/([0-9]{4})([0-9]{2})([0-9]{2})/#)
            ?? text.wholeMatch(of: #/([0-9]{4})\s*年\s*([0-9]{1,2})\s*月\s*([0-9]{1,2})\s*[日号號]/#) {
            return NumericReading(AppleScriptDate(year: Int(m.1), month: Int(m.2), day: Int(m.3)))
        }
        // 12.04.2027: no region writes the month first with dots.
        if let m = text.wholeMatch(of: #/([0-9]{1,2})\s*\.\s*([0-9]{1,2})\s*\.\s*([0-9]{4})/#) {
            return NumericReading(AppleScriptDate(year: Int(m.3), month: Int(m.2), day: Int(m.1)))
        }
        // 04/12/2027 is April in one region and December in another: only one possible day will do.
        if let m = text.wholeMatch(of: #/([0-9]{1,2})([-/])([0-9]{1,2})\2([0-9]{4})/#) {
            let monthFirst = AppleScriptDate(year: Int(m.4), month: Int(m.1), day: Int(m.3))
            let dayFirst = AppleScriptDate(year: Int(m.4), month: Int(m.3), day: Int(m.1))
            if let monthFirst, let dayFirst, monthFirst != dayFirst { return .noCertainDay }
            return NumericReading(monthFirst ?? dayFirst)
        }
        // Any other text without letters, and digits joined by a sign (12/4, 4/12/27, 12-15 April).
        let hasLetters = text.contains(where: \.isLetter)
        let hasJoinedDigits = removingTimes(text).contains(#/[0-9]\s*[^\p{L}\p{N}\s,]\s*[0-9]/#)
        return hasLetters && !hasJoinedDigits ? .notInDigits : .noCertainDay
    }

    /// A date in words: what macOS detects in the text, or a date in the language of `locale`.
    private static func words(_ text: String, now: Date, calendar: Calendar, locale: Locale) -> AppleScriptDate? {
        if let date = detected(text, calendar), keepsWrittenNumbers(date, text, now: now, calendar: calendar) {
            return date
        }
        for style in [DateFormatter.Style.medium, .long, .full] {
            let formatter = DateFormatter()  // strict: it refuses 30 February
            formatter.locale = locale
            formatter.timeZone = calendar.timeZone
            formatter.dateStyle = style
            formatter.timeStyle = .none
            if let date = formatter.date(from: text) { return AppleScriptDate(date, calendar) }
        }
        return nil
    }

    private static func detected(_ text: String, _ calendar: Calendar) -> AppleScriptDate? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue) else { return nil }
        let matches = detector.matches(in: text, range: NSRange(text.startIndex..., in: text))
        guard matches.count == 1, let match = matches.first, match.duration == 0, let date = match.date else { return nil }
        var calendar = calendar
        if let written = match.timeZone { calendar.timeZone = written }
        return AppleScriptDate(date, calendar)
    }

    /// Whether `date` agrees with the numbers in `text`. The detector rolls 30 February over to
    /// 2 March, and may read only part of the text.
    private static func keepsWrittenNumbers(_ date: AppleScriptDate, _ text: String, now: Date, calendar: Calendar) -> Bool {
        if let m = text.firstMatch(of: #/([0-9]{1,2})\s*[月월]\s*([0-9]{1,2})\s*[日号號일]/#),
           Int(m.1) != date.month || Int(m.2) != date.day { return false }
        let numbers = removingTimes(text).matches(of: #/[0-9]+/#).map { String($0.output) }
        let years = numbers.filter { $0.count == 4 }
        guard years.allSatisfy({ Int($0) == date.year }) else { return false }
        let others = numbers.filter { $0.count != 4 }.compactMap(Int.init)
        if others.isEmpty || others.contains(date.day) { return true }
        // "in 3 days", "in 2 weeks"; a number beside a month is a day of that month
        if text.contains(#/\b(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)|[月월]/#.ignoresCase()) { return false }
        return others.contains { number in
            number < 1000 && [(Calendar.Component.day, number), (.day, 7 * number), (.month, number), (.year, number)].contains {
                calendar.date(byAdding: $0.0, value: $0.1, to: now).flatMap { AppleScriptDate($0, calendar) } == date
            }
        }
    }

    /// `text` without times of day, whose digits say nothing about the day.
    private static func removingTimes(_ text: String) -> String {
        text.replacing(#/[0-9]{1,2}:[0-9]{2}(?::[0-9]{2})?/#, with: " ")
            .replacing(#/[0-9]{1,2}\s*[ap]\.?m\b\.?/#.ignoresCase(), with: " ")
    }
}
