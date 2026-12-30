import SwiftUI

/// Shows the tab bar for the signed-in user's role.
/// Main tabs open each feature's starting screen (Features/<Feature>/Views/...HomeView).
/// Tabs still showing 'TabPlaceholder' belong to a feature too, each person should swap in their view when it's ready.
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
    /// This is shared by Discover and Map (F1), so both tabs show the same activities and saved hearts.
    @State private var discoveryStore = DiscoveryStore()
    @State private var explorerLocation = ExplorerLocation()

    /// The device's real width class; the TabView itself is told it's compact (see `phBottomTabBar`).
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        TabView {
            Tab("Discover", systemImage: "safari") { DiscoveryHomeView().phTabContent(sizeClass) }
            Tab("Map", systemImage: "map") { ExplorerMapView().environment(\.horizontalSizeClass, sizeClass) }
            Tab("Feed", systemImage: "person.2") { SocialHomeView().phTabContent(sizeClass) }   // Feed | Messages (F8 + F6)
            Tab("Profile", systemImage: "person.crop.circle") { ProfileHomeView().phTabContent(sizeClass) }   // includes Hobby Log
        }
        .phBottomTabBar()
        .tint(.phBrand)
        .environment(discoveryStore)
        .environment(explorerLocation)
        // Keep distances on every Explorer screen measured from the latest location or area.
        .onChange(of: explorerLocation.revision, initial: true) {
            discoveryStore.origin = explorerLocation.origin
        }
    }
}

struct ProviderTabs: View {
    /// Shared by Dashboard and Calendar (F2), so both tabs show the same listings and slots.
    @State private var providerStore = ProviderStore()
    /// Provider side of Reviews (F7): pick one of my activities, read its reviews and reply.
    @State private var reviewsViewModel = ReviewsViewModel()
    @Environment(ReviewsStore.self) private var reviewsStore
    @Environment(SessionStore.self) private var session
    @State private var selectedTab = ProviderTab.dashboard

    enum ProviderTab: Hashable {
        case dashboard, calendar, reviews, account
    }

    /// The device's real width class; the TabView itself is told it's compact (see `phBottomTabBar`).
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Dashboard", systemImage: "square.grid.2x2", value: .dashboard) { ProviderListingsHomeView().phTabContent(sizeClass) }
            Tab("Calendar", systemImage: "calendar", value: .calendar) { EventCalendarView().phTabContent(sizeClass) }
            Tab("Reviews", systemImage: "star.bubble", value: .reviews) { ReviewsHomeView(viewModel: reviewsViewModel).phTabContent(sizeClass) }
            Tab("Account", systemImage: "person.crop.circle", value: .account) { ProfileHomeView().phTabContent(sizeClass) }
        }
        .phBottomTabBar()
        .tint(.phBrand)
        .environment(providerStore)
        // "See reviews & reply" on Manage listing (F2) opens that listing in the Reviews tab (F7).
        .onChange(of: providerStore.reviewsRequestListingId) { _, listingId in
            guard let listingId else { return }
            reviewsViewModel.selectListing(listingId)
            selectedTab = .reviews
            providerStore.reviewsRequestListingId = nil
        }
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
    /// The device's real width class; the TabView itself is told it's compact (see `phBottomTabBar`).
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        TabView {
            Tab("Events", systemImage: "calendar.badge.plus") { CommunityEventsHomeView().phTabContent(sizeClass) }
            Tab("Feed", systemImage: "person.2") { SocialHomeView().phTabContent(sizeClass) }   // Feed | Messages (F8 + F6)
            Tab("Account", systemImage: "person.crop.circle") { ProfileHomeView().phTabContent(sizeClass) }
        }
        .phBottomTabBar()
        .tint(.phBrand)
    }
}

struct AdminTabs: View {
    /// The device's real width class; the TabView itself is told it's compact (see `phBottomTabBar`).
    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        TabView {
            Tab("Home", systemImage: "chart.bar") { AdminHomeView().phTabContent(sizeClass) }
            Tab("Listings", systemImage: "list.bullet.rectangle") { TabPlaceholder(title: "Listings", systemImage: "list.bullet.rectangle").phTabContent(sizeClass) }
            Tab("Reports", systemImage: "flag") { ReviewReportsAdminView().phTabContent(sizeClass) }   // F7 reported reviews and replies
            Tab("Users", systemImage: "person.3") { TabPlaceholder(title: "Users", systemImage: "person.3").phTabContent(sizeClass) }
            Tab("Log", systemImage: "clock.arrow.circlepath") { TabPlaceholder(title: "Log", systemImage: "clock.arrow.circlepath").phTabContent(sizeClass) }
        }
        .phBottomTabBar()
        .tint(.phBrand)
    }
}

#Preview("Explorer") { RoleTabView(role: .explorer).environment(SessionStore()) }
#Preview("Admin") { RoleTabView(role: .admin).environment(SessionStore()) }

extension View {
    /// iPad shows a TabView's tabs at the top by default. Telling only the TabView that it's
    /// compact width keeps Discover / Map / Feed / Profile at the bottom, like on iPhone.
    /// Each tab's content gets the real width class back with `phTabContent`.
    func phBottomTabBar() -> some View {
        environment(\.horizontalSizeClass, .compact)
    }

    /// A tab's screen: the device's real width class again, and the iPad column (`phAdaptiveWidth`).
    func phTabContent(_ sizeClass: UserInterfaceSizeClass?) -> some View {
        phAdaptiveWidth()
            .environment(\.horizontalSizeClass, sizeClass)
    }
}
