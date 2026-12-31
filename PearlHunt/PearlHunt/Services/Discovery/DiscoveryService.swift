import Foundation
import FirebaseFirestore

/// Firestore reads and writes for Explorers (F1): approved listings, upcoming sessions,
/// saved activities (`users/{uid}/savedActivities/{listingId}`) and listing reports.
struct DiscoveryService {
    private var db: Firestore { Firestore.firestore() }
    private let listingService = ListingService()

    /// Approved listings. The sample catalog is written when it's missing, and refreshed when
    /// this version of the app has activities or photos that Firestore doesn't have yet.
    func fetchApprovedListings() async throws -> [Listing] {
        var listings = try await listingService.fetchApprovedListings()
        let catalog = ExplorerCatalog.make()
        let stored = Dictionary(listings.compactMap { listing in listing.id.map { ($0, listing) } },
                                uniquingKeysWith: { first, _ in first })
        // New activities, or ones whose photo changed since they were saved.
        let outdated = catalog.listings.filter { listing in
            guard let id = listing.id, let saved = stored[id] else { return true }
            return saved.photoURLs != listing.photoURLs
        }
        guard !outdated.isEmpty else { return listings }

        let outdatedIds = Set(outdated.compactMap(\.id))
        let newIds = outdatedIds.subtracting(stored.keys)
        // Existing sessions keep their bookings; only brand-new activities get sessions written.
        try await writeCatalog(ExplorerCatalog.Bundle(
            listings: outdated,
            slots: catalog.slots.filter { newIds.contains($0.activityId) }
        ))
        listings.removeAll { outdatedIds.contains($0.id ?? "") }
        return listings + outdated
    }

    /// How far ahead Discover reads sessions. Enough for "This weekend", "Popular this week",
    /// date filters and the day planner, while keeping Firestore reads (and the daily quota) low.
    /// Booking (F3) reads an activity's later sessions itself.
    static let sessionWindow: TimeInterval = 21 * 24 * 60 * 60

    /// Sessions in the next three weeks, for every listing, kept live: after the first read
    /// Firestore only charges for sessions that change (new bookings, new sessions), instead of
    /// every session again each time Discover reloads. `onChange` also says whether the snapshot
    /// came from the device's cache. Stop it with `remove()` on the returned registration.
    func listenToUpcomingSlots(
        onChange: @escaping ([ListingSlot], _ isFromCache: Bool) -> Void,
        onError: @escaping () -> Void
    ) -> ListenerRegistration {
        let windowEnd = Date.now.addingTimeInterval(Self.sessionWindow)
        return db.collection(FirestoreCollections.timeSlots)
            .whereField("startDate", isGreaterThan: Timestamp(date: .now))
            .whereField("startDate", isLessThan: Timestamp(date: windowEnd))
            .addSnapshotListener { snapshot, error in
                guard let snapshot else {
                    if let error { print("[Discovery] sessions listener error:", error.localizedDescription) }
                    onError()
                    return
                }
                let slots = snapshot.documents.compactMap { try? $0.data(as: ListingSlot.self) }
                onChange(slots.sorted { $0.startDate < $1.startDate }, snapshot.metadata.isFromCache)
            }
    }

    /// Writes the sample sessions in the next three weeks that aren't in Firestore yet, as the
    /// days roll on; sessions already saved (and their bookings) are left alone. The listener
    /// picks the new sessions up. Best effort: if another phone wrote the same sessions first,
    /// the security rules refuse the overwrite, and Discover should still load.
    func topUpCatalogSlots(existing: [ListingSlot]) async {
        let windowEnd = Date.now.addingTimeInterval(Self.sessionWindow)
        let savedIds = Set(existing.compactMap(\.id))
        await writeCatalogSlots(ExplorerCatalog.make().slots.filter {
            $0.startDate < windowEnd && !savedIds.contains($0.id ?? "")
        })
    }

    /// The same top-up when Discover reads `listingStats`: only sample sessions later than the
    /// newest one the stats already list. Rewriting an existing session would reset its bookings,
    /// and the stats can lag a few seconds behind, so earlier sessions are never touched.
    func topUpCatalogSlots(stats: [String: ListingStats]) async {
        let windowEnd = Date.now.addingTimeInterval(Self.sessionWindow)
        await writeCatalogSlots(ExplorerCatalog.make().slots.filter { slot in
            guard slot.startDate < windowEnd, let sessions = stats[slot.activityId]?.sessions else { return false }
            return slot.startDate > (sessions.map(\.start).max() ?? .distantPast)
        })
    }

    private func writeCatalogSlots(_ slots: [ListingSlot]) async {
        guard !slots.isEmpty else { return }
        try? await writeCatalog(ExplorerCatalog.Bundle(listings: [], slots: slots))
    }

    // MARK: Listing stats (Cloud Functions)

    /// Every listing's rating and next three weeks of sessions from `listingStats`, kept live.
    /// About one read per listing instead of one per session and review. The documents are
    /// written only by Cloud Functions (`firebase/functions`); see `ListingStats`.
    func listenToListingStats(
        onChange: @escaping ([String: ListingStats], _ isFromCache: Bool) -> Void,
        onError: @escaping () -> Void
    ) -> ListenerRegistration {
        db.collection(FirestoreCollections.listingStats).addSnapshotListener { snapshot, error in
            guard let snapshot else {
                if let error { print("[Discovery] listing stats listener error:", error.localizedDescription) }
                onError()
                return
            }
            var stats: [String: ListingStats] = [:]
            for document in snapshot.documents {
                stats[document.documentID] = ListingStats(document.data())
            }
            onChange(stats, snapshot.metadata.isFromCache)
        }
    }

    private func writeCatalog(_ catalog: ExplorerCatalog.Bundle) async throws {
        let encoder = Firestore.Encoder()
        var writes: [(DocumentReference, [String: Any])] = []
        for listing in catalog.listings {
            guard let id = listing.id else { continue }
            writes.append((db.collection(FirestoreCollections.listings).document(id), try encoder.encode(listing)))
        }
        for slot in catalog.slots {
            guard let id = slot.id else { continue }
            writes.append((db.collection(FirestoreCollections.timeSlots).document(id), try encoder.encode(slot)))
        }
        // A Firestore batch holds at most 500 writes.
        for start in stride(from: 0, to: writes.count, by: 400) {
            let batch = db.batch()
            for (document, data) in writes[start..<min(start + 400, writes.count)] {
                batch.setData(data, forDocument: document)
            }
            try await batch.commit()
        }
    }

    // MARK: Saved

    private func savedCollection(uid: String) -> CollectionReference {
        db.collection(FirestoreCollections.users).document(uid).collection(FirestoreCollections.savedActivities)
    }

    func fetchSavedIds(uid: String) async throws -> [String] {
        let snapshot = try await savedCollection(uid: uid).order(by: "savedAt", descending: true).getDocuments()
        return snapshot.documents.map(\.documentID)
    }

    func setSaved(_ saved: Bool, listingId: String, uid: String) async throws {
        let document = savedCollection(uid: uid).document(listingId)
        if saved {
            try await document.setData(["listingId": listingId, "savedAt": Timestamp(date: .now)])
        } else {
            try await document.delete()
        }
    }

    // MARK: Reports

    /// Sends a listing report to the moderation queue (handled by F7 / F10).
    func reportListing(_ listingId: String, reason: String, reporterId: String) async throws {
        try await db.collection(FirestoreCollections.reports).addDocument(data: [
            "targetType": "listing",
            "targetId": listingId,
            "reason": reason,
            "reporterId": reporterId,
            "status": "open",
            "createdAt": Timestamp(date: .now)
        ])
    }

    // MARK: Ratings (F7)

    /// The live star rating of each listing, worked out from its F7 reviews
    /// (`reviews/{listingId}/entries`). It counts the same reviews as the Reviews screen:
    /// deleted reviews and ratings removed by an admin are left out.
    /// Reads the listing's non-deleted reviews and averages them here. (A Firestore
    /// average aggregation would be cheaper but needs a composite index on `entries`
    /// that the project doesn't have, so every card fell back to the sample rating.)
    /// Listings whose reviews couldn't be read are missing from the result.
    func fetchRatings(listingIds: [String]) async -> [String: ListingRating] {
        let reviews = db.collection(FirestoreCollections.reviews)
        let queries = listingIds.map { id in
            (id, reviews.document(id).collection("entries").whereField("isDeleted", isEqualTo: false))
        }
        return await withTaskGroup(of: (String, ListingRating)?.self) { group in
            for (id, query) in queries {
                group.addTask {
                    let snapshot: QuerySnapshot
                    do {
                        snapshot = try await query.getDocuments(source: .server)
                    } catch {
                        print("[Discovery] rating for \(id) failed: \(error.localizedDescription)")
                        return nil
                    }
                    let stars = snapshot.documents.compactMap { document -> Double? in
                        let fields = document.data()
                        guard fields["ratingRemoved"] as? Bool != true else { return nil }
                        return (fields["rating"] as? NSNumber)?.doubleValue
                    }
                    let average = stars.isEmpty ? 0 : stars.reduce(0, +) / Double(stars.count)
                    return (id, ListingRating(average: average, count: stars.count))
                }
            }
            var ratings: [String: ListingRating] = [:]
            for await case let (id, rating)? in group {
                ratings[id] = rating
            }
            return ratings
        }
    }
}

/// A listing's average rating and number of reviews, read from F7.
struct ListingRating: Equatable {
    let average: Double
    let count: Int

}

/// One listing's summary from `listingStats/{listingId}`, kept up to date by Cloud Functions
/// when its sessions are booked or changed (F2 / F3) and when its reviews change (F7).
struct ListingStats {
    struct Session {
        let id: String
        let start: Date
        let end: Date
        let capacity: Int
        let booked: Int
        let waitlist: Int
    }

    /// Nil until a function has counted the listing's reviews.
    let rating: ListingRating?
    /// Sessions in the next three weeks; nil until a function has summarised them.
    let sessions: [Session]?

    init(_ fields: [String: Any]) {
        if let count = (fields["reviewCount"] as? NSNumber)?.intValue {
            rating = ListingRating(average: (fields["rating"] as? NSNumber)?.doubleValue ?? 0, count: count)
        } else {
            rating = nil
        }
        sessions = (fields["sessions"] as? [[String: Any]])?.compactMap { session in
            guard let id = session["id"] as? String,
                  let start = (session["start"] as? Timestamp)?.dateValue() else { return nil }
            return Session(
                id: id, start: start,
                end: (session["end"] as? Timestamp)?.dateValue() ?? start,
                capacity: (session["capacity"] as? NSNumber)?.intValue ?? 0,
                booked: (session["booked"] as? NSNumber)?.intValue ?? 0,
                waitlist: (session["waitlist"] as? NSNumber)?.intValue ?? 0
            )
        }
    }
}
