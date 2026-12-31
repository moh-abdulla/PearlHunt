import Foundation

// Builds the Reviews (F7) types from the app's shared models, so the reviews
// screens always work with real listings (F1 / F2) and the signed-in user.

extension ReviewListing {
    /// Nil for a listing that hasn't been saved to Firestore yet (no id).
    init?(listing: Listing) {
        guard let id = listing.id else { return nil }
        self.init(id: id, providerID: listing.providerId,
                  title: listing.title, providerName: listing.providerName,
                  reviewCount: listing.reviewCount)
    }
}

extension ReviewActor {
    /// Nil when nobody is signed in.
    init?(user: AppUser?) {
        guard let user, let id = user.id, !id.isEmpty else { return nil }
        self.init(id: id, name: user.fullName, role: user.role)
    }
}
