import Foundation

// the hobby log's achievement badge for feature 4. they're gonna be earned automatically from the hobby log,
// and saved in the same badges and userBadges collections as the admin badge tools (feature 10),
// so admins can see them and take them away
enum AchievementBadge: String, CaseIterable, Identifiable {
    case firstPearl = "first-pearl"
    case fivePearls = "five-pearls"
    case tenPearls = "ten-pearls"
    case explorer = "explorer"
    case voyager = "voyager"
    case onARoll = "on-a-roll"
    case beenThere = "been-there"

    // also the document id in the badges collection
    var id: String { rawValue }

    var name: String {
        switch self {
        case .firstPearl: "First Pearl"
        case .fivePearls: "Five Pearls"
        case .tenPearls: "Ten Pearls"
        case .explorer: "Explorer"
        case .voyager: "Voyager"
        case .onARoll: "On a Roll"
        case .beenThere: "Been There"
        }
    }

    var howToEarn: String {
        switch self {
        case .firstPearl: "Log your first activity."
        case .fivePearls: "Log 5 activities."
        case .tenPearls: "Log 10 activities."
        case .explorer: "Try 3 different categories."
        case .voyager: "Try 5 different categories."
        case .onARoll: "Log something 4 weeks in a row."
        case .beenThere: "Add a past booking to your hobby log."
        }
    }

    var systemImage: String {
        switch self {
        case .firstPearl: "circle.circle.fill"
        case .fivePearls: "circle.hexagongrid.fill"
        case .tenPearls: "sparkles"
        case .explorer: "map.fill"
        case .voyager: "sailboat.fill"
        case .onARoll: "flame.fill"
        case .beenThere: "ticket.fill"
        }
    }

    // how far along the user is, ex, 6 of 10 entries
    func progress(_ stats: HobbyStats) -> (current: Int, goal: Int) {
        switch self {
        case .firstPearl: (min(stats.entryCount, 1), 1)
        case .fivePearls: (min(stats.entryCount, 5), 5)
        case .tenPearls: (min(stats.entryCount, 10), 10)
        case .explorer: (min(stats.categoryCount, 3), 3)
        case .voyager: (min(stats.categoryCount, 5), 5)
        case .onARoll: (min(stats.longestWeekStreak, 4), 4)
        case .beenThere: (min(stats.loggedBookingCount, 1), 1)
        }
    }

    func isEarned(_ stats: HobbyStats) -> Bool {
        let progress = progress(stats)
        return progress.current >= progress.goal
    }
}

// the numbers the badges and the stat boxes are worked out from
struct HobbyStats {
    let entryCount: Int
    let categoryCount: Int
    let loggedBookingCount: Int
    let currentWeekStreak: Int
    let longestWeekStreak: Int

    init(entries: [HobbyEntry], calendar: Calendar = .current, now: Date = .now) {
        entryCount = entries.count
        categoryCount = Set(entries.map(\.category)).count
        loggedBookingCount = entries.filter { $0.bookingId != nil }.count

        // the start of every week that has at least one entry
        let weeks = Set(entries.compactMap { calendar.dateInterval(of: .weekOfYear, for: $0.date)?.start })
        currentWeekStreak = HobbyStats.currentStreak(weeks: weeks, calendar: calendar, now: now)
        longestWeekStreak = HobbyStats.longestStreak(weeks: weeks, calendar: calendar)
    }

    // weeks in a row with an entry, counting back from this week. if this week has no entry yet,
    // it counts back from last week, so the streak isn't lost before the week is over
    private static func currentStreak(weeks: Set<Date>, calendar: Calendar, now: Date) -> Int {
        guard var week = calendar.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        if !weeks.contains(week) {
            guard let lastWeek = calendar.date(byAdding: .weekOfYear, value: -1, to: week) else { return 0 }
            week = lastWeek
        }
        var streak = 0
        while weeks.contains(week) {
            streak += 1
            guard let previous = calendar.date(byAdding: .weekOfYear, value: -1, to: week) else { break }
            week = previous
        }
        return streak
    }

    // the longest run of weeks in a row with an entry, at any time
    private static func longestStreak(weeks: Set<Date>, calendar: Calendar) -> Int {
        var longest = 0
        var run = 0
        var previous: Date?
        for week in weeks.sorted() {
            if let previous, calendar.date(byAdding: .weekOfYear, value: 1, to: previous) == week {
                run += 1
            } else {
                run = 1
            }
            longest = max(longest, run)
            previous = week
        }
        return longest
    }
}
