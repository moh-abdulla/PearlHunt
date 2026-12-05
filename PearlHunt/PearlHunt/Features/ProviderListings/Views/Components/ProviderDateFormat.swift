import Foundation

/// Date text used across the provider screens, in the same style as the Figma:
/// "21 Oct", "FRI 30 OCT", "Sat 14 Nov • 10:00", "26 Oct – 1 Nov".
enum ProviderDateFormat {
    private static func formatter(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = format
        return formatter
    }

    private static let dayMonth = formatter("d MMM")
    private static let weekdayDayMonth = formatter("EEE d MMM")
    private static let time24 = formatter("HH:mm")
    private static let monthYear = formatter("MMMM yyyy")

    /// "21 Oct"
    static func shortDate(_ date: Date) -> String { dayMonth.string(from: date) }

    /// "FRI 30 OCT"
    static func dayHeading(_ date: Date) -> String { weekdayDayMonth.string(from: date).uppercased() }

    /// "Sat 14 Nov"
    static func weekdayDate(_ date: Date) -> String { weekdayDayMonth.string(from: date) }

    /// "10:00"
    static func time(_ date: Date) -> String { time24.string(from: date) }

    /// "10:00 – 12:00"
    static func timeRange(_ start: Date, _ end: Date) -> String { "\(time(start)) – \(time(end))" }

    /// "Sat 14 Nov • 10:00"
    static func session(_ date: Date) -> String { "\(weekdayDate(date)) • \(time(date))" }

    /// "November 2026"
    static func month(_ date: Date) -> String { monthYear.string(from: date) }

    /// "26 Oct – 1 Nov"
    static func range(_ interval: DateInterval) -> String {
        let last = interval.end.addingTimeInterval(-1)
        return "\(shortDate(interval.start)) – \(shortDate(last))"
    }

    /// A Monday-first calendar, used for week views.
    static var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_GB")
        calendar.firstWeekday = 2
        return calendar
    }

    /// The Monday–Sunday week that contains `date`.
    static func week(containing date: Date) -> DateInterval {
        calendar.dateInterval(of: .weekOfYear, for: date) ?? DateInterval(start: date, duration: 7 * 86_400)
    }
}
