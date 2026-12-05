import Foundation
import Observation

struct MonthSection: Identifiable {
    let id: Date
    let title: String
    let entries: [HobbyEntry]
}

@MainActor
@Observable
final class HobbyLogViewModel {
    private(set) var entries: [HobbyEntry] = []
    var selectedCategory: String?

    func load() {
        // sprint 2: load the user's entries from firestore instead
        entries = HobbyEntry.samples.sorted { $0.date > $1.date }
    }

    var categories: [String] {
        Array(Set(entries.map(\.category))).sorted()
    }

    var filteredEntries: [HobbyEntry] {
        guard let selectedCategory else { return entries }
        return entries.filter { $0.category == selectedCategory }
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

    var thisMonthCount: Int {
        let calendar = Calendar.current
        return entries.filter { calendar.isDate($0.date, equalTo: .now, toGranularity: .month) }.count
    }
}
