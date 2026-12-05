import SwiftUI

/// Every screen an Explorer can push from Discover or the Map.
enum DiscoveryRoute: Hashable {
    case category(DiscoverCategory?)
    case notifications
    case bookings

    @ViewBuilder
    var destination: some View {
        switch self {
        case .category(let category):
            CategoryListView(initialCategory: category)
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
