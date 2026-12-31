import Foundation
import Observation

struct MonthSection: Identifiable {
    let id: Date
    let title: String
    let entries: [HobbyEntry]
}

// the date filter on the hobby log
enum HobbyDateRange: String, CaseIterable, Identifiable {
    case allTime = "All time"
    case thisMonth = "This month"
    case lastThreeMonths = "Last 3 months"
    case thisYear = "This year"

    var id: String { rawValue }

    func contains(_ date: Date, calendar: Calendar = .current, now: Date = .now) -> Bool {
        switch self {
        case .allTime:
            return true
        case .thisMonth:
            return calendar.isDate(date, equalTo: now, toGranularity: .month)
        case .lastThreeMonths:
            guard let start = calendar.date(byAdding: .month, value: -3, to: now) else { return true }
            return date >= start
        case .thisYear:
            return calendar.isDate(date, equalTo: now, toGranularity: .year)
        }
    }
}

@MainActor
@Observable
final class HobbyLogViewModel {
    private(set) var entries: [HobbyEntry] = []
    var selectedCategory: String?
    var selectedRange: HobbyDateRange = .allTime
    private(set) var isLoading = false
    var errorMessage: String?

    // badges the user has now, and every badge they've ever been given
    private(set) var earnedBadgeIds: Set<String> = []
    private var everGivenBadgeIds: Set<String> = []
    // badges an admin gave by hand, shown as earned whatever the entries say
    private var adminBadgeIds: Set<String> = []
    // badges are only given out once we know which ones the user already has
    private var hasLoadedAwards = false
    // set when saving an entry earns new badges, shows the "New badge!" sheet
    var newBadges: [AchievementBadge] = []

    private let service = HobbyLogService()
    private let badgeService = BadgeService()

    func load(userId: String?) async {
        guard let userId else {
            entries = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            entries = try await service.fetchEntries(userId: userId)
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
            return
        }

        await loadAwards(userId: userId)
        // this also catches badges earned somewhere else, like Add to log on My bookings
        await checkBadges(userId: userId)
    }

    private func loadAwards(userId: String) async {
        guard let awards = try? await badgeService.fetchAwards(userId: userId) else { return }
        earnedBadgeIds = awards.active
        everGivenBadgeIds = awards.everGiven
        adminBadgeIds = awards.byAdmin
        hasLoadedAwards = true
    }

    // this is called after the new entry screen saves, so the list updates without reloading
    func add(_ entry: HobbyEntry) {
        entries.append(entry)
        entries.sort { $0.date > $1.date }
    }

    // swaps in the entry after it's been edited
    func update(_ entry: HobbyEntry) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index] = entry
        entries.sort { $0.date > $1.date }
        resetCategoryIfEmpty()
    }

    // if that was the last entry in the chosen category, go back to All
    private func resetCategoryIfEmpty() {
        if let selectedCategory, !categories.contains(selectedCategory) {
            self.selectedCategory = nil
        }
    }

    // a badge the hobby log gave locks again if the entries behind it are deleted,
    // and comes back without a new popup if they qualify again
    func delete(_ entry: HobbyEntry) async {
        errorMessage = nil
        do {
            try await service.deleteEntry(entry)
            entries.removeAll { $0.id == entry.id }
            resetCategoryIfEmpty()
        } catch {
            errorMessage = "Couldn't delete the entry. \(error.localizedDescription)"
        }
    }

    // gives any badge the entries now qualify for. a badge an admin took away isn't given back
    func checkBadges(userId: String?) async {
        guard let userId else { return }
        if !hasLoadedAwards { await loadAwards(userId: userId) }
        guard hasLoadedAwards else { return }
        let stats = self.stats
        let earnedNow = AchievementBadge.allCases.filter {
            $0.isEarned(stats) && !everGivenBadgeIds.contains($0.id)
        }
        guard !earnedNow.isEmpty else { return }

        do {
            try await badgeService.award(earnedNow, to: userId)
            for badge in earnedNow {
                earnedBadgeIds.insert(badge.id)
                everGivenBadgeIds.insert(badge.id)
            }
            newBadges = earnedNow
        } catch {
            errorMessage = "Couldn't save your new badge. \(error.localizedDescription)"
        }
    }

    // a saved badge only counts if the entries still qualify for it, so On a Roll
    // can't show as earned with no week streak behind it. admin badges always count
    func isEarned(_ badge: AchievementBadge) -> Bool {
        guard earnedBadgeIds.contains(badge.id) else { return false }
        return adminBadgeIds.contains(badge.id) || badge.isEarned(stats)
    }

    var stats: HobbyStats {
        HobbyStats(entries: entries)
    }

    var categories: [String] {
        Array(Set(entries.map(\.category))).sorted()
    }

    var filteredEntries: [HobbyEntry] {
        entries.filter { entry in
            (selectedCategory == nil || entry.category == selectedCategory) && selectedRange.contains(entry.date)
        }
    }

    var isFiltering: Bool {
        selectedCategory != nil || selectedRange != .allTime
    }

    var sections: [MonthSection] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: filteredEntries) { entry in
            calendar.dateInterval(of: .month, for: entry.date)?.start ?? entry.date
        }
        return grouped.keys.sorted(by: >).map { month in
            MonthSection(
                id: month,
                title: month.formatted(.dateTime.month(.wide).year()),
                entries: grouped[month] ?? []
            )
        }
    }

    var totalCount: Int { entries.count }

    var categoryCount: Int { categories.count }

    var weekStreak: Int { stats.currentWeekStreak }

    // the On a Roll badge uses this one, so it's shown when it's higher than the current streak
    var bestWeekStreak: Int { stats.longestWeekStreak }

    var earnedCount: Int {
        AchievementBadge.allCases.filter(isEarned).count
    }
}
