import Foundation

// MARK: - Dates

/// Date helpers: start of the day, days ago, and short date texts.
extension Date {
    private static let dayKeyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static let shortDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE d MMM"
        return f
    }()

    private static let mediumFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    /// "2026-11-27" — stable key for per-day records.
    var dayKey: String { Date.dayKeyFormatter.string(from: self) }
    var startOfDay: Date { Calendar.current.startOfDay(for: self) }
    /// "Fri 27 Nov"
    var shortDay: String { Date.shortDayFormatter.string(from: self) }
    /// "27 Nov 2026"
    var mediumDate: String { Date.mediumFormatter.string(from: self) }
    /// "2 hr. ago"
    var relativeText: String { Date.relativeFormatter.localizedString(for: self, relativeTo: Date()) }

    func daysAgo(_ n: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: -n, to: self) ?? self
    }

    func isSameDay(as other: Date) -> Bool {
        Calendar.current.isDate(self, inSameDayAs: other)
    }

    /// The calendar week (per the device locale) that contains this date.
    var weekInterval: DateInterval {
        Calendar.current.dateInterval(of: .weekOfYear, for: self)
            ?? DateInterval(start: startOfDay, duration: 7 * 24 * 3600)
    }
}

// MARK: - Numbers

/// Turns numbers into text and text into numbers.
enum Format {
    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.usesGroupingSeparator = true
        return f
    }()

    /// 1500 -> "1,500"; 7.5 (decimals: 1) -> "7.5"
    static func number(_ value: Double, decimals: Int = 0) -> String {
        formatter.minimumFractionDigits = 0
        formatter.maximumFractionDigits = decimals
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }

    /// Parses user input, accepting "," or "." as the decimal separator.
    static func parse(_ text: String) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        return Double(cleaned)
    }

    static func percent(_ fraction: Double) -> String {
        "\(Int((fraction * 100).rounded()))%"
    }
}
