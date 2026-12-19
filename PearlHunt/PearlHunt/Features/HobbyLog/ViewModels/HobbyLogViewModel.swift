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
    private(set) var isLoading = false
    var errorMessage: String?

    private let service = HobbyLogService()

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
        }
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
    }

    func delete(_ entry: HobbyEntry) async {
        do {
            try await service.deleteEntry(entry)
            entries.removeAll { $0.id == entry.id }
            // if that was the last entry in the chosen category, go back to All
            if let selectedCategory, !categories.contains(selectedCategory) {
                self.selectedCategory = nil
            }
        } catch {
            errorMessage = "Couldn't delete the entry. \(error.localizedDescription)"
        }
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
