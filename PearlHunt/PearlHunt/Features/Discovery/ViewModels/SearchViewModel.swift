import Foundation
import Observation

/// The filters from the Filters sheet. Saved on the phone so they're applied again
/// the next time the explorer opens Search.
struct SearchFilters: Codable, Equatable {
    static let priceRange: ClosedRange<Double> = 0...50
    static let anyDistance: Double = 30

    var categories: Set<DiscoverCategory> = []
    var minPrice: Double = priceRange.lowerBound
    var maxPrice: Double = priceRange.upperBound
    var fromDate: Date?
    var toDate: Date?
    var maxDistance: Double = anyDistance          // 30 means "any distance"
    var difficulties: Set<DifficultyLevel> = []
    var areas: Set<String> = []
    var settings: Set<ActivitySetting> = []

    static let areaOptions = ["Manama", "Muharraq", "Riffa", "Seef", "A'Ali", "Adliya", "Tubli"]

    var hasPriceFilter: Bool {
        minPrice > Self.priceRange.lowerBound || maxPrice < Self.priceRange.upperBound
    }

    var isEmpty: Bool { self == SearchFilters() }

    /// One removable chip per active filter, e.g. "Pottery ×", "BHD 5–25 ×".
    var chips: [(label: String, remove: (inout SearchFilters) -> Void)] {
        var chips: [(String, (inout SearchFilters) -> Void)] = []
        for category in categories.sorted(by: { $0.rawValue < $1.rawValue }) {
            chips.append((category.rawValue, { $0.categories.remove(category) }))
        }
        if hasPriceFilter {
            chips.append(("BHD \(Int(minPrice))–\(Int(maxPrice))", {
                $0.minPrice = Self.priceRange.lowerBound
                $0.maxPrice = Self.priceRange.upperBound
            }))
        }
        if let fromDate, let toDate {
            chips.append(("\(ProviderDateFormat.shortDate(fromDate)) – \(ProviderDateFormat.shortDate(toDate))", {
                $0.fromDate = nil
                $0.toDate = nil
            }))
        }
        if maxDistance < Self.anyDistance {
            chips.append(("Within \(Int(maxDistance)) km", { $0.maxDistance = Self.anyDistance }))
        }
        for level in DifficultyLevel.allCases where difficulties.contains(level) {
            chips.append((level.rawValue, { $0.difficulties.remove(level) }))
        }
        for area in areas.sorted() {
            chips.append((area, { $0.areas.remove(area) }))
        }
        for setting in ActivitySetting.allCases where settings.contains(setting) {
            chips.append((setting.rawValue, { $0.settings.remove(setting) }))
        }
        return chips
    }
}

enum SearchSort: String, CaseIterable, Codable, Identifiable {
    case relevance = "Relevance"
    case priceLowToHigh = "Price: low to high"
    case rating = "Rating"
    case distance = "Distance"

    var id: String { rawValue }
}

/// Search state: the typed keyword, recent searches, filters and sort order,
/// and the matching activities.
@MainActor
@Observable
final class SearchViewModel {
    static let popularSearches = ["Diving", "Painting", "Horse riding", "Surfing"]

    var query = ""
    var filters: SearchFilters { didSet { saveFilters() } }
    var sort: SearchSort = .relevance
    private(set) var recentSearches: [String]

    private let defaults = UserDefaults.standard
    private let filtersKey = "discovery.searchFilters"
    private let recentsKey = "discovery.recentSearches"

    init(category: DiscoverCategory? = nil) {
        let saved = (defaults.data(forKey: filtersKey)).flatMap { try? JSONDecoder().decode(SearchFilters.self, from: $0) }
        var filters = saved ?? SearchFilters()
        if let category { filters.categories = [category] }
        self.filters = filters
        recentSearches = defaults.stringArray(forKey: recentsKey) ?? ["kayak", "cooking class"]
    }

    // MARK: Recent searches

    func commitSearch() {
        let term = query.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return }
        recentSearches.removeAll { $0.caseInsensitiveCompare(term) == .orderedSame }
        recentSearches.insert(term, at: 0)
        recentSearches = Array(recentSearches.prefix(5))
        defaults.set(recentSearches, forKey: recentsKey)
    }

    func removeRecent(_ term: String) {
        recentSearches.removeAll { $0 == term }
        defaults.set(recentSearches, forKey: recentsKey)
    }

    func clearFilters() {
        filters = SearchFilters()
    }

    private func saveFilters() {
        if let data = try? JSONEncoder().encode(filters) {
            defaults.set(data, forKey: filtersKey)
        }
    }

    // MARK: Results

    /// Activities that match the keyword and every filter, in the chosen order.
    func results(in store: DiscoveryStore) -> [Listing] {
        let term = query.trimmingCharacters(in: .whitespaces).lowercased()
        let matches = store.listings.filter { listing in
            (term.isEmpty || matchesKeyword(listing, term)) && passesFilters(listing, store: store)
        }
        switch sort {
        case .relevance:
            return matches.sorted { relevance($0, term) == relevance($1, term) ? $0.rating > $1.rating
                                                                                 : relevance($0, term) > relevance($1, term) }
        case .priceLowToHigh:
            return matches.sorted { $0.pricePerPerson < $1.pricePerPerson }
        case .rating:
            return matches.sorted { $0.rating > $1.rating }
        case .distance:
            guard store.origin != nil else { return matches }
            return matches.sorted { (store.distance(to: $0) ?? 0) < (store.distance(to: $1) ?? 0) }
        }
    }

    private func matchesKeyword(_ listing: Listing, _ term: String) -> Bool {
        let fields = [listing.title, listing.category, listing.locationName, listing.providerName, listing.description]
        let words = term.split(separator: " ").map(String.init)
        // Every word must appear somewhere, so "pottery aali" still finds Pottery for Beginners in A'Ali.
        return words.allSatisfy { word in
            fields.contains { $0.lowercased().replacingOccurrences(of: "'", with: "").contains(word.replacingOccurrences(of: "'", with: "")) }
        }
    }

    /// Title starts with the keyword (3), title contains it (2), anything else (1).
    private func relevance(_ listing: Listing, _ term: String) -> Int {
        let title = listing.title.lowercased()
        if !term.isEmpty && title.hasPrefix(term) { return 3 }
        if !term.isEmpty && title.contains(term) { return 2 }
        return 1
    }

    private func passesFilters(_ listing: Listing, store: DiscoveryStore) -> Bool {
        if !filters.categories.isEmpty && !filters.categories.contains(where: { $0.matches(listing) }) { return false }
        if listing.pricePerPerson < filters.minPrice || listing.pricePerPerson > filters.maxPrice { return false }
        if !filters.difficulties.isEmpty && !filters.difficulties.contains(listing.level) { return false }
        if !filters.settings.isEmpty && !filters.settings.contains(listing.settingKind) { return false }
        if !filters.areas.isEmpty {
            let place = listing.locationName.lowercased()
            if !filters.areas.contains(where: { place.contains($0.lowercased()) }) { return false }
        }
        if filters.maxDistance < SearchFilters.anyDistance, let distance = store.distance(to: listing),
           distance > filters.maxDistance { return false }
        if let from = filters.fromDate, let to = filters.toDate {
            let start = Calendar.current.startOfDay(for: from)
            let end = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: to)) ?? to
            let hasSession = store.upcomingSlots(for: listing.id ?? "").contains { $0.startDate >= start && $0.startDate < end }
            if !hasSession { return false }
        }
        return true
    }
}
