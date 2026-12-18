import Foundation
import FirebaseFirestore

/// Firestore reads and writes for Explorers (F1): approved listings, upcoming sessions,
/// saved activities (`users/{uid}/savedActivities/{listingId}`) and listing reports.
struct DiscoveryService {
    private var db: Firestore { Firestore.firestore() }
    private let listingService = ListingService()

    /// Approved listings, with the sample catalog written once if it's missing.
    func fetchApprovedListings() async throws -> [Listing] {
        var listings = try await listingService.fetchApprovedListings()
        if !listings.contains(where: { $0.id?.hasPrefix(ExplorerCatalog.idPrefix) == true }) {
            let catalog = ExplorerCatalog.make()
            try await writeCatalog(catalog)
            listings += catalog.listings
        }
        return listings
    }

    /// Sessions from now on, for every listing.
    func fetchUpcomingSlots() async throws -> [ListingSlot] {
        let snapshot = try await db.collection(FirestoreCollections.timeSlots)
            .whereField("startDate", isGreaterThan: Timestamp(date: .now))
            .getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: ListingSlot.self) }
            .sorted { $0.startDate < $1.startDate }
    }

    private func writeCatalog(_ catalog: ExplorerCatalog.Bundle) async throws {
        let batch = db.batch()
        let encoder = Firestore.Encoder()
        for listing in catalog.listings {
            guard let id = listing.id else { continue }
            batch.setData(try encoder.encode(listing), forDocument: db.collection(FirestoreCollections.listings).document(id))
        }
        for slot in catalog.slots {
            guard let id = slot.id else { continue }
            batch.setData(try encoder.encode(slot), forDocument: db.collection(FirestoreCollections.timeSlots).document(id))
        }
        try await batch.commit()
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
}
