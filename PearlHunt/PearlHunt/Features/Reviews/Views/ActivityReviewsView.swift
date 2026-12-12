import SwiftUI

/// "See reviews" on Activity Detail (F1) opens this screen. It finds the real listing,
/// the signed-in explorer and whether they attended the activity, then shows F7's reviews.
struct ActivityReviewsView: View {
    let listingId: String

    @Environment(DiscoveryStore.self) private var discoveryStore
    @Environment(WaitlistStore.self) private var bookings
    @Environment(ReviewsStore.self) private var reviewsStore
    @Environment(SessionStore.self) private var session

    var body: some View {
        Group {
            if let listing = discoveryStore.listing(id: listingId).flatMap({ ReviewListing(listing: $0) }),
               let actor = ReviewActor(user: session.currentUser) {
                ExplorerReviewsView(store: reviewsStore, listing: listing,
                                    actor: actor, hasAttended: hasAttended)
                    // ExplorerReviewsView draws its own header with a back button.
                    .toolbar(.hidden, for: .navigationBar)
            } else {
                EmptyStateView(systemImage: "star.bubble", title: "Reviews unavailable",
                               message: "This activity may no longer be available.")
                    .phScreenBackground()
            }
        }
        .toolbar(.hidden, for: .tabBar)
    }

    /// Only explorers the provider marked as attended (F2 check-in) can write a review.
    private var hasAttended: Bool {
        bookings.bookings.contains { $0.activityId == listingId && $0.isAttended }
    }
}
