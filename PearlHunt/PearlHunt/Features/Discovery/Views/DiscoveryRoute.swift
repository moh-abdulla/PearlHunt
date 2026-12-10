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
    case bookingDetails(String)
    case reschedule(String)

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
        case .booking(let id):
            // Pick a time slot. Full slots offer the waitlist (F15); open slots continue to Booking (F4).
            ChooseSlotView(listingId: id)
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
            // My bookings with the F15 Waitlist tab, Reschedule and Cancel; merges into Booking (F4).
            BookingsAndWaitlistView()
        case .bookingDetails(let id):
            BookingDetailsView(bookingId: id)
        case .reschedule(let id):
            RescheduleView(bookingId: id)
        }
    }
}
