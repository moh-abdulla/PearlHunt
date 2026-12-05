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
        case .reviews:
            // F7 (Reviews & Ratings) shows the reviews for this activity.
            PlaceholderContent(systemImage: "star.bubble")
                .navigationTitle("Reviews")
        case .booking:
            // F4 (Booking) takes over from Book now: pick a date and time slot, then confirm.
            PlaceholderContent(systemImage: "ticket")
                .navigationTitle("Book")
        case .search(let category, let opensFilters):
            SearchView(category: category, opensFilters: opensFilters)
        case .directions(let id):
            DirectionsView(listingId: id)
        case .planOuting:
            PlanOutingView()
        case .notifications:
            PlaceholderContent(systemImage: "bell")
                .navigationTitle("Notifications")
        case .bookings:
            // My bookings belongs to Booking (F4); its placeholder content is shown until it's merged.
            PlaceholderContent(systemImage: "ticket")
                .navigationTitle("My bookings")
        }
    }
}
