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

    /// The areas to offer in the Filters sheet, taken from where the activities actually are,
    /// so a new listing in a new area adds its own chip. "Diyar Al Muharraq" and "Manama Souq"
    /// are folded into "Muharraq" and "Manama", because picking those already matches them.
    static func areaOptions(for listings: [Listing]) -> [String] {
        let areas = Set(listings.map(\.area).filter { !$0.isEmpty })
        return areas.filter { area in
            !areas.contains { $0 != area && area.localizedCaseInsensitiveContains($0) }
        }
        .sorted { $0.localizedCompare($1) == .orderedAscending }
    }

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
    case priceHighToLow = "Price: high to low"
    case rating = "Rating"
    case distance = "Distance"

    var id: String { rawValue }

    /// Short name for the Sort button, e.g. "Price ↑".
    var shortName: String {
        switch self {
        case .priceLowToHigh: "Price ↑"
        case .priceHighToLow: "Price ↓"
        default: rawValue
        }
    }

    /// How the order is decided, shown under the option in the Sort sheet.
    var explanation: String? {
        switch self {
        case .relevance: "Best match to your words first: the title, then the category, then the place or provider. Equal matches show the higher-rated activity first."
        case .rating: "Highest-rated first."
        case .distance: "Uses your location, or the area you set on the Map if location is off."
        default: nil
        }
    }
}

/// Search state: the typed keyword, recent searches, filters and sort order,
/// and the matching activities.
@MainActor
@Observable
final class SearchViewModel {
    static let popularSearches = ["Diving", "Painting", "Horse riding", "Surfing"]

    var query = ""
    var filters: SearchFilters { didSet { saveFilters() } }
    var sort: SearchSort { didSet { defaults.set(sort.rawValue, forKey: sortKey) } }
    private(set) var recentSearches: [String]

    private let defaults = UserDefaults.standard
    private let filtersKey = "discovery.searchFilters"
    private let recentsKey = "discovery.recentSearches"
    private let sortKey = "discovery.searchSort"

    init(category: DiscoverCategory? = nil) {
        let saved = (defaults.data(forKey: filtersKey)).flatMap { try? JSONDecoder().decode(SearchFilters.self, from: $0) }
        var filters = saved ?? SearchFilters()
        if let category { filters.categories = [category] }
        self.filters = filters
        sort = defaults.string(forKey: sortKey).flatMap(SearchSort.init(rawValue:)) ?? .relevance
        recentSearches = defaults.stringArray(forKey: recentsKey) ?? ["kayak", "cooking class"]
    }

    // MARK: Recent searches

    /// Adds the search to Recent searches. `term` is the activity's name when a result was
    /// opened while typing, so "Pottery for" isn't saved half-typed. Single letters aren't saved.
    func commitSearch(_ term: String? = nil) {
        let term = (term ?? query).trimmingCharacters(in: .whitespaces)
        guard term.count >= 2 else { return }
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
        case .priceHighToLow:
            return matches.sorted { $0.pricePerPerson > $1.pricePerPerson }
        case .rating:
            return matches.sorted { $0.rating > $1.rating }
        case .distance:
            guard store.origin != nil else { return matches }
            return matches.sorted { (store.distance(to: $0) ?? 0) < (store.distance(to: $1) ?? 0) }
        }
    }

    private func matchesKeyword(_ listing: Listing, _ term: String) -> Bool {
        let fields = [listing.title, listing.category, listing.locationName, listing.providerName].map(Self.normalized)
        let words = term.split(separator: " ").map { Self.normalized(String($0)) }
        // Every word must appear somewhere, so "pottery aali" still finds Pottery for Beginners in A'Ali.
        return words.allSatisfy { word in fields.contains { $0.contains(word) } }
    }

    /// Lower-cased, without accents and without any kind of apostrophe, so "A’Ali" (the iPhone
    /// keyboard's curly one), "A'Ali" and "aali" all match.
    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { !"'’‘`´".contains($0) }
    }

    /// How well an activity matches the typed words, highest first:
    /// title starts with them (5), a title word starts with them (4), title contains them (3),
    /// category matches (2), only the place or provider matches (1). No words typed: all 0.
    private func relevance(_ listing: Listing, _ term: String) -> Int {
        guard !term.isEmpty else { return 0 }
        let term = Self.normalized(term)
        let title = Self.normalized(listing.title)
        if title.hasPrefix(term) { return 5 }
        if title.split(separator: " ").contains(where: { $0.hasPrefix(term) }) { return 4 }
        if title.contains(term) { return 3 }
        if Self.normalized(listing.category).contains(term) { return 2 }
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
