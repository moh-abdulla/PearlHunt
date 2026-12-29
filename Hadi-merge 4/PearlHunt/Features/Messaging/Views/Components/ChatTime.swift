import Foundation

/// Date labels used across F6.
nonisolated enum ChatTime {
    /// Messages list: "2:10 pm", "Yesterday", "Mon", "3 Dec".
    static func listLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return date.formatted(date: .omitted, time: .shortened).lowercased()
        }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        if let days = calendar.dateComponents([.day], from: date, to: .now).day, days < 7 {
            return date.formatted(.dateTime.weekday(.abbreviated))
        }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }

    /// Chat day separator: "Today", "Yesterday", "Mon 14 Dec".
    static func dayLabel(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        return date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    /// Small time under a message: "2:10 pm".
    static func timeLabel(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened).lowercased()
    }
}
