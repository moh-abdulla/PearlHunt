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

    /// Sessions from now on, for every listing. Sample sessions are topped up so the catalog
    /// always has six weeks of dates; sessions already saved (and their bookings) are left alone.
    func fetchUpcomingSlots() async throws -> [ListingSlot] {
        let snapshot = try await db.collection(FirestoreCollections.timeSlots)
            .whereField("startDate", isGreaterThan: Timestamp(date: .now))
            .getDocuments()
        var slots = snapshot.documents.compactMap { try? $0.data(as: ListingSlot.self) }
        let savedIds = Set(snapshot.documents.map(\.documentID))
        let missing = ExplorerCatalog.make().slots.filter { !savedIds.contains($0.id ?? "") }
        // Best effort: if another phone wrote the same sessions first, the security rules refuse
        // the overwrite, and Discover should still load.
        if !missing.isEmpty, (try? await writeCatalog(ExplorerCatalog.Bundle(listings: [], slots: missing))) != nil {
            slots += missing
        }
        return slots.sorted { $0.startDate < $1.startDate }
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
    /// Listings whose reviews couldn't be read are missing from the result.
    func fetchRatings(listingIds: [String]) async -> [String: ListingRating] {
        var ratings: [String: ListingRating] = [:]
        for id in listingIds {
            guard let snapshot = try? await db.collection(FirestoreCollections.reviews)
                .document(id).collection("entries")
                .whereField("isDeleted", isEqualTo: false)
                .getDocuments() else { continue }
            let stars = snapshot.documents.compactMap { document -> Double? in
                let fields = document.data()
                guard fields["ratingRemoved"] as? Bool != true else { return nil }
                return (fields["rating"] as? NSNumber)?.doubleValue
            }
            ratings[id] = ListingRating(stars: stars)
        }
        return ratings
    }
}

/// A listing's average rating and number of reviews, read from F7.
struct ListingRating: Equatable {
    let average: Double
    let count: Int

    init(stars: [Double]) {
        count = stars.count
        average = stars.isEmpty ? 0 : stars.reduce(0, +) / Double(stars.count)
    }
}
