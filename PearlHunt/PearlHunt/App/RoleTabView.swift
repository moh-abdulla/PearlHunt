import SwiftUI

/// Shows the tab bar for the signed-in user's role.
/// Main tabs open each feature's starting screen (Features/<Feature>/Views/...HomeView).
/// Tabs still showing `TabPlaceholder` belong to a feature too — swap in your view when it's ready.
struct RoleTabView: View {
    let role: UserRole

    var body: some View {
        switch role {
        case .explorer: ExplorerTabs()
        case .provider: ProviderTabs()
        case .host: HostTabs()
        case .admin: AdminTabs()
        }
    }
}

struct ExplorerTabs: View {
    /// Shared by Discover and Map (F1), so both tabs show the same activities and saved hearts.
    @State private var discoveryStore = DiscoveryStore()
    @State private var explorerLocation = ExplorerLocation()
    /// Bookings and waitlist entries (F15), shared by My Bookings and the spot offer screen.
    @State private var waitlistStore = WaitlistStore()
    @State private var notifier = WaitlistNotifier.shared
    @Environment(SessionStore.self) private var session

    var body: some View {
        TabView {
            Tab("Discover", systemImage: "safari") { DiscoveryHomeView() }
            Tab("Map", systemImage: "map") { ExplorerMapView() }
            Tab("Feed", systemImage: "person.2") { SocialHomeView() }
            Tab("Profile", systemImage: "person.crop.circle") { ProfileHomeView() }   // includes Hobby Log
        }
        .tint(.phBrand)
        // Tapping a "Spot available" notification opens the Confirm within 15 minutes screen.
        .fullScreenCover(item: offerBinding) { offer in
            SpotOfferView(entryId: offer.id)
        }
        .task { await waitlistStore.start(for: session.currentUser) }
        .environment(discoveryStore)
        .environment(explorerLocation)
        .environment(waitlistStore)
        // Keep distances on every Explorer screen measured from the latest location or area.
        .onChange(of: explorerLocation.revision, initial: true) {
            discoveryStore.origin = explorerLocation.origin
        }
    }

    private struct OpenedOffer: Identifiable {
        let id: String
    }

    private var offerBinding: Binding<OpenedOffer?> {
        Binding(get: { notifier.openedEntryId.map(OpenedOffer.init) },
                set: { notifier.openedEntryId = $0?.id })
    }
}

struct ProviderTabs: View {
    /// Shared by Dashboard and Calendar (F2), so both tabs show the same listings and slots.
    @State private var providerStore = ProviderStore()
    /// Provider side of Reviews (F7): pick one of my activities, read its reviews and reply.
    @State private var reviewsViewModel = ReviewsViewModel()
    @Environment(ReviewsStore.self) private var reviewsStore
    @Environment(SessionStore.self) private var session

    var body: some View {
        TabView {
            Tab("Dashboard", systemImage: "square.grid.2x2") { ProviderListingsHomeView() }
            Tab("Calendar", systemImage: "calendar") { EventCalendarView() }
            Tab("Reviews", systemImage: "star.bubble") { ReviewsHomeView(viewModel: reviewsViewModel) }
            Tab("Account", systemImage: "person.crop.circle") { ProfileHomeView() }
        }
        .tint(.phBrand)
        .environment(providerStore)
        .task(id: session.stateKey) {
            reviewsViewModel.configure(store: reviewsStore, actor: ReviewActor(user: session.currentUser))
        }
        // The Reviews tab lists the provider's real activities from F2, kept in step with any edits.
        .task(id: reviewListingsKey) {
            reviewsStore.replaceListings(reviewListings)
        }
    }

    private var reviewListings: [ReviewListing] {
        providerStore.listings.compactMap { ReviewListing(listing: $0) }
    }

    private var reviewListingsKey: String {
        reviewListings.map { "\($0.id)|\($0.title)" }.joined(separator: ",")
    }
}

struct HostTabs: View {
    var body: some View {
        TabView {
            Tab("Events", systemImage: "calendar.badge.plus") { CommunityEventsHomeView() }
            Tab("Feed", systemImage: "person.2") { SocialHomeView() }
            Tab("Messages", systemImage: "bubble.left.and.bubble.right") { MessagingHomeView() }
            Tab("Account", systemImage: "person.crop.circle") { ProfileHomeView() }
        }
        .tint(.phBrand)
    }
}

struct AdminTabs: View {
    var body: some View {
        TabView {
            Tab("Home", systemImage: "chart.bar") { AdminHomeView() }
            Tab("Listings", systemImage: "list.bullet.rectangle") { TabPlaceholder(title: "Listings", systemImage: "list.bullet.rectangle") }
            Tab("Reports", systemImage: "flag") { ReviewReportsAdminView() }   // F7 reported reviews and replies
            Tab("Users", systemImage: "person.3") { TabPlaceholder(title: "Users", systemImage: "person.3") }
            Tab("Log", systemImage: "clock.arrow.circlepath") { TabPlaceholder(title: "Log", systemImage: "clock.arrow.circlepath") }
        }
        .tint(.phBrand)
    }
}

#Preview("Explorer") { RoleTabView(role: .explorer).environment(SessionStore()) }
#Preview("Admin") { RoleTabView(role: .admin).environment(SessionStore()) }
