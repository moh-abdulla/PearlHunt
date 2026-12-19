import SwiftUI

/// "See reviews" on Activity Detail (F1) opens this screen. It finds the real listing,
/// the signed-in explorer and whether they attended the activity, then shows F7's reviews.
struct ActivityReviewsView: View {
    let listingId: String

    @Environment(DiscoveryStore.self) private var discoveryStore
    @Environment(ReviewsStore.self) private var reviewsStore
    @Environment(SessionStore.self) private var session

    /// Only explorers the provider marked as attended (F2 check-in) can write a review.
    /// Checked against the explorer's bookings (F3).
    @State private var hasAttended = false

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
        .task {
            guard let userId = session.currentUser?.id else { return }
            hasAttended = await BookingService().hasAttended(userId: userId, activityId: listingId)
        }
    }
}
