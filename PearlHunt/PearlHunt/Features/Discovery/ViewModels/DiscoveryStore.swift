import Foundation
import CoreLocation
import Observation
import FirebaseFirestore

/// Shared state for the Explorer's Discover and Map tabs: approved listings (published by
/// providers in F2), their upcoming sessions, and the activities the explorer saved.
/// Created once in `ExplorerTabs` and read with `@Environment(DiscoveryStore.self)`.
@MainActor
@Observable
final class DiscoveryStore {
    enum Phase: Equatable {
        case idle, loading, loaded, failed
    }

    private(set) var phase: Phase = .idle
    private(set) var listings: [Listing] = []
    private(set) var slots: [ListingSlot] = []
    private(set) var savedIds: [String] = []

    /// The point distances are measured from: the explorer's location or the area they set
    /// manually. Set by `ExplorerLocation`.
    var origin: CLLocationCoordinate2D?

    private var uid: String?
    private let service = DiscoveryService()

    /// Where sessions and ratings come from. `stats`: the `listingStats` documents kept by Cloud
    /// Functions (~1 read per listing). `legacy`: every session and review, used until the
    /// functions are deployed. `unknown` until the server has answered once.
    private enum Source { case unknown, stats, legacy }
    @ObservationIgnored private var source = Source.unknown
    @ObservationIgnored private var stats: [String: ListingStats] = [:]
    @ObservationIgnored nonisolated(unsafe) private var statsListener: ListenerRegistration?

    /// Live sessions for the next three weeks, legacy source only (see `startListeningToSlots`).
    @ObservationIgnored nonisolated(unsafe) private var slotsListener: ListenerRegistration?
    @ObservationIgnored private var didTopUpSlots = false

    deinit {
        statsListener?.remove()
        slotsListener?.remove()
    }

    // MARK: Loading

    func load(for user: AppUser?) async {
        uid = user?.id
        if phase != .loaded { phase = .loading }
        do {
            // Listings first: on the very first load this also writes the sample catalog and its sessions.
            let fetched = try await service.fetchApprovedListings().map { listing in
                var listing = listing
                ExplorerCatalog.applyCurrentDetails(to: &listing)
                return listing
            }
            listings = Self.removingDuplicates(fetched)
            await loadSessions()
            if let uid {
                savedIds = (try? await service.fetchSavedIds(uid: uid)) ?? savedIds
            }
            // Ratings before showing Discover, so "Featured" and "Popular" don't reshuffle a moment later.
            if source == .legacy { await applyLiveRatings() }
            phase = .loaded
        } catch {
            if listings.isEmpty { phase = .failed }
        }
    }

    /// Swaps every listing's saved rating for the live one from its reviews (F7), so cards,
    /// "Best rated" ordering and the provider profile match what explorers actually wrote.
    func applyLiveRatings() async {
        let ratings = await service.fetchRatings(listingIds: listings.compactMap(\.id))
        for index in listings.indices {
            if let id = listings[index].id, let live = ratings[id] {
                listings[index].apply(live)
            }
        }
    }

    /// Updates one listing after its reviews were read or changed on the Reviews screens.
    func updateRating(listingId: String, average: Double?, count: Int) {
        guard let index = listings.firstIndex(where: { $0.id == listingId }) else { return }
        listings[index].rating = average ?? 0
        listings[index].reviewCount = count
    }

    /// The same activity can exist twice (a provider's own copy and the sample catalog);
    /// keep one per title and location, preferring the provider's real listing.
    private static func removingDuplicates(_ listings: [Listing]) -> [Listing] {
        var seen = Set<String>()
        let isCatalog = { (listing: Listing) in listing.id?.hasPrefix(ExplorerCatalog.idPrefix) == true }
        let ordered = listings.filter { !isCatalog($0) } + listings.filter(isCatalog)
        return ordered.filter { listing in
            // Same title within about a kilometre: the area text can differ ("Seef" vs "Manama")
            // for the same place, so it isn't used.
            let place = "\((listing.latitude * 100).rounded())|\((listing.longitude * 100).rounded())"
            let key = "\(listing.title.lowercased())|\(place)"
            return seen.insert(key).inserted
        }
    }

    // MARK: Lookups

    func listing(id: String) -> Listing? {
        listings.first { $0.id == id }
    }

    /// Listings for a category chip (nil means All), best rated first.
    func listings(in category: DiscoverCategory?) -> [Listing] {
        listings
            .filter { category?.matches($0) ?? true }
            .sorted { $0.rating > $1.rating }
    }

    /// "Popular this week": the activities with the most people booked into sessions in the next
    /// seven days. Booking (F3) updates each session's `bookedCount`, so this follows real bookings;
    /// ties fall back to the listing's all-time booking count.
    var popular: [Listing] {
        let booked = bookedThisWeek
        return Array(listings.sorted {
            let left = booked[$0.id ?? ""] ?? 0
            let right = booked[$1.id ?? ""] ?? 0
            return left == right ? $0.bookingCount > $1.bookingCount : left > right
        }.prefix(5))
    }

    /// People booked per listing in sessions starting within the next seven days.
    var bookedThisWeek: [String: Int] {
        let weekEnd = Date.now.addingTimeInterval(7 * 24 * 60 * 60)
        return slots
            .filter { $0.startDate > .now && $0.startDate < weekEnd }
            .reduce(into: [:]) { $0[$1.activityId, default: 0] += $1.bookedCount }
    }

    /// Sessions and ratings from `listingStats` when the Cloud Functions are deployed, otherwise
    /// from every session and review (`legacy`). The stats listener is started once and stays live.
    private func loadSessions() async {
        switch source {
        case .stats:
            applyStats()   // listings were just reloaded; put the live numbers back on them
            return
        case .legacy:
            await startListeningToSlots()
            return
        case .unknown:
            break
        }
        guard statsListener == nil else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var loading: CheckedContinuation<Void, Never>? = continuation
            statsListener = service.listenToListingStats(
                onChange: { [weak self] latest, isFromCache in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        if latest.isEmpty {
                            // Nothing cached: let Discover show, and wait for the server.
                            // The server has no stats: the functions aren't deployed yet.
                            if !isFromCache { self.useLegacySource(whileLoading: loading != nil) }
                        } else {
                            self.source = .stats
                            self.stats = latest
                            self.applyStats()
                            if !isFromCache && !self.didTopUpSlots {
                                self.didTopUpSlots = true
                                Task { await self.service.topUpCatalogSlots(stats: latest) }
                            }
                        }
                        loading?.resume()
                        loading = nil
                    }
                },
                onError: { [weak self] in
                    MainActor.assumeIsolated {
                        // Most likely the `listingStats` rule isn't published yet.
                        self?.useLegacySource(whileLoading: loading != nil)
                        loading?.resume()
                        loading = nil
                    }
                }
            )
        }
        if source == .legacy { await startListeningToSlots() }
    }

    /// Switches to reading every session and review. While `load` is waiting it carries on with
    /// the legacy source itself; otherwise (the server answered later) it's started here.
    private func useLegacySource(whileLoading: Bool) {
        guard source != .legacy else { return }
        source = .legacy
        statsListener?.remove()
        statsListener = nil
        if !whileLoading {
            Task {
                await startListeningToSlots()
                await applyLiveRatings()
            }
        }
    }

    /// Puts the stats' ratings on the listings and turns their sessions into `slots`.
    private func applyStats() {
        var latest: [ListingSlot] = []
        for index in listings.indices {
            guard let id = listings[index].id, let entry = stats[id] else { continue }
            if let rating = entry.rating { listings[index].apply(rating) }
            for session in entry.sessions ?? [] where session.start > .now {
                latest.append(ListingSlot(
                    id: session.id, activityId: id, activityTitle: listings[index].title,
                    providerId: listings[index].providerId, startDate: session.start, endDate: session.end,
                    capacity: session.capacity, bookedCount: session.booked, waitlistCount: session.waitlist
                ))
            }
        }
        slots = latest.sorted { $0.startDate < $1.startDate }
    }

    /// Keeps `slots` live, so "Popular this week" and spots left follow new bookings (F3) without
    /// re-reading every session on each visit or pull-to-refresh. Started once; returns after the
    /// first snapshot so Discover's sections are ready when it shows.
    private func startListeningToSlots() async {
        guard slotsListener == nil else { return }
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            var firstSnapshot: CheckedContinuation<Void, Never>? = continuation
            slotsListener = service.listenToUpcomingSlots(
                onChange: { [weak self] latest, isFromCache in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        self.slots = latest
                        // Only a server snapshot shows which sample sessions are really missing.
                        if !isFromCache && !self.didTopUpSlots {
                            self.didTopUpSlots = true
                            Task { await self.service.topUpCatalogSlots(existing: latest) }
                        }
                        firstSnapshot?.resume()
                        firstSnapshot = nil
                    }
                },
                onError: { [weak self] in
                    MainActor.assumeIsolated {
                        // The listener stops after an error; the next load starts a new one.
                        self?.slotsListener = nil
                        firstSnapshot?.resume()
                        firstSnapshot = nil
                    }
                }
            )
        }
    }

    /// "Featured today": one of the five best-rated activities that has a photo, changing each day.
    var featured: Listing? {
        let top = listings
            .filter { !$0.photoURLs.isEmpty }
            .sorted { $0.rating == $1.rating ? $0.reviewCount > $1.reviewCount : $0.rating > $1.rating }
            .prefix(5)
        guard !top.isEmpty else { return nil }
        let day = Calendar.current.ordinality(of: .day, in: .year, for: .now) ?? 0
        return top[top.startIndex + day % top.count]
    }

    /// "Near you": the closest activities to the explorer's location or chosen area.
    /// Empty until a location is known.
    var nearby: [Listing] {
        guard let origin else { return [] }
        return Array(listings.sorted { $0.distance(from: origin) < $1.distance(from: origin) }.prefix(8))
    }

    /// "This weekend": activities with a session on the coming Friday or Saturday, soonest first.
    var thisWeekend: [(listing: Listing, start: Date)] {
        let calendar = Calendar.current
        let weekEnd = Date.now.addingTimeInterval(7 * 24 * 60 * 60)
        var firstSession: [String: Date] = [:]
        for slot in slots where slot.startDate > .now && slot.startDate < weekEnd && slot.spotsLeft > 0 {
            let weekday = calendar.component(.weekday, from: slot.startDate)
            guard weekday == 6 || weekday == 7 else { continue }   // Friday, Saturday
            if firstSession[slot.activityId].map({ slot.startDate < $0 }) ?? true {
                firstSession[slot.activityId] = slot.startDate
            }
        }
        var upcoming: [(listing: Listing, start: Date)] = []
        for listing in listings {
            if let id = listing.id, let start = firstSession[id] {
                upcoming.append((listing: listing, start: start))
            }
        }
        upcoming.sort { $0.start < $1.start }
        return Array(upcoming.prefix(8))
    }

    /// Activities in the categories the explorer saves most, excluding ones already saved.
    var recommended: [Listing] {
        let favourite = favouriteCategories
        let pool = listings.filter { !savedIds.contains($0.id ?? "") }
        let matches = pool.filter { favourite.contains($0.categoryKind) }
        let fallback = pool.sorted { $0.rating > $1.rating }
        return Array((matches + fallback.filter { !matches.contains($0) }).prefix(3))
    }

    /// The categories of saved activities, most common first.
    var favouriteCategories: [ActivityCategory] {
        let counts = Dictionary(grouping: savedListings, by: \.categoryKind).mapValues(\.count)
        return counts.sorted { $0.value == $1.value ? $0.key.rawValue < $1.key.rawValue : $0.value > $1.value }.map(\.key)
    }

    func listings(byProvider providerId: String) -> [Listing] {
        listings.filter { $0.providerId == providerId }
    }

    func upcomingSlots(for listingId: String) -> [ListingSlot] {
        slots.filter { $0.activityId == listingId && $0.startDate > .now }
    }

    /// Distance from the current origin, or nil when no location is known yet.
    func distance(to listing: Listing) -> Double? {
        origin.map { listing.distance(from: $0) }
    }

    // MARK: Saved

    var savedListings: [Listing] {
        savedIds.compactMap { listing(id: $0) }
    }

    func isSaved(_ listing: Listing) -> Bool {
        savedIds.contains(listing.id ?? "")
    }

    /// Saves or un-saves an activity. The heart updates straight away and is put back if saving fails.
    func toggleSaved(_ listing: Listing) async {
        guard let id = listing.id else { return }
        let saving = !savedIds.contains(id)
        if saving { savedIds.insert(id, at: 0) } else { savedIds.removeAll { $0 == id } }
        guard let uid else { return }
        do {
            try await service.setSaved(saving, listingId: id, uid: uid)
        } catch {
            if saving { savedIds.removeAll { $0 == id } } else { savedIds.insert(id, at: 0) }
        }
    }

    // MARK: Reports

    func report(_ listing: Listing, reason: String) async throws {
        guard let id = listing.id else { return }
        try await service.reportListing(id, reason: reason, reporterId: uid ?? "anonymous")
    }
}
