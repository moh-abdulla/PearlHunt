import Foundation
import FirebaseFirestore

/// Reads and writes provider listings in Firestore (`listings/{id}`).
struct ListingService {
    private var collection: CollectionReference {
        Firestore.firestore().collection(FirestoreCollections.listings)
    }

    /// All listings owned by one provider, newest first.
    func fetchListings(providerId: String) async throws -> [Listing] {
        let snapshot = try await collection.whereField("providerId", isEqualTo: providerId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: Listing.self) }
            .sorted { $0.createdAt > $1.createdAt }
    }

    /// Keeps listening to one provider's listings, so an admin's approve or reject decision (F9)
    /// reaches the dashboard straight away. Call `remove()` on the result to stop.
    func listenToListings(providerId: String,
                          onChange: @escaping @MainActor ([Listing]) -> Void) -> ListenerRegistration {
        collection.whereField("providerId", isEqualTo: providerId).addSnapshotListener { snapshot, _ in
            guard let snapshot else { return }
            let listings = snapshot.documents
                .compactMap { try? $0.data(as: Listing.self) }
                .sorted { $0.createdAt > $1.createdAt }
            Task { @MainActor in onChange(listings) }
        }
    }

    /// Listings that admins approved — the ones Explorers can see and book.
    func fetchApprovedListings() async throws -> [Listing] {
        let snapshot = try await collection.whereField("status", isEqualTo: ListingStatus.approved.rawValue).getDocuments()
        return snapshot.documents.compactMap { try? $0.data(as: Listing.self) }
    }

    /// Saves a new listing and returns it with its Firestore id.
    func createListing(_ listing: Listing) async throws -> Listing {
        let ref = collection.document()
        try await ref.setData(Firestore.Encoder().encode(listing))
        var saved = listing
        saved.id = ref.documentID
        return saved
    }

    /// Overwrites an existing listing with the new values.
    func updateListing(_ listing: Listing) async throws {
        guard let id = listing.id else { throw ListingServiceError.missingId }
        try await collection.document(id).setData(Firestore.Encoder().encode(listing))
    }

    func updateStatus(listingId: String, to status: ListingStatus) async throws {
        try await collection.document(listingId).updateData(["status": status.rawValue])
    }
}

enum ListingServiceError: LocalizedError {
    case missingId

    var errorDescription: String? {
        switch self {
        case .missingId: "This listing hasn't been saved yet."
        }
    }
}
