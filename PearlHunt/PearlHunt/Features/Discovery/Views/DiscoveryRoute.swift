import SwiftUI

/// Every screen an Explorer can push from Discover or the Map.
enum DiscoveryRoute: Hashable {
    case category(DiscoverCategory?)
    case notifications
    case bookings
    case detail(String)
    case provider(String)
    case saved
    case messages
    case reviews(String)
    case booking(String)
    case search(DiscoverCategory?, opensFilters: Bool)
    case directions(String)
    case planOuting

    @ViewBuilder
    var destination: some View {
        switch self {
        case .category(let category):
            CategoryListView(initialCategory: category)
        case .detail(let id):
            ActivityDetailView(listingId: id)
        case .provider(let id):
            ProviderProfileView(providerId: id)
        case .saved:
            SavedActivitiesView()
        case .messages:
            // F6 (Messaging) owns this screen; its placeholder content is shown until it's ready.
            PlaceholderContent(systemImage: "bubble.left.and.bubble.right")
                .navigationTitle("Messages")
        case .reviews(let id):
            // F7 (Reviews & Ratings): read, write and report reviews for this activity.
            ActivityReviewsView(listingId: id)
        case .booking(let id):
            // F3 (Booking, Mohamed): pick a time, then book, pay, or join the waitlist if it's full.
            BookingFlowView(listingId: id)
        case .search(let category, let opensFilters):
            SearchView(category: category, opensFilters: opensFilters)
        case .directions(let id):
            DirectionsView(listingId: id)
        case .planOuting:
            PlanOutingView()
        case .notifications:
            // F5's inbox (Hadi): the same notifications as the bell on the Profile tab.
            NotificationsInboxView()
        case .bookings:
            // F3 (Booking, Mohamed) which has upcoming, waitlist, past and cancelled, with reschedule and cancel.
            MyBookingsView()
        }
    }
}
