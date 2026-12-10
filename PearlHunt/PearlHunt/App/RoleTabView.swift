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

    var body: some View {
        TabView {
            Tab("Dashboard", systemImage: "square.grid.2x2") { ProviderListingsHomeView() }
            Tab("Calendar", systemImage: "calendar") { EventCalendarView() }
            Tab("Reviews", systemImage: "star.bubble") { ReviewsHomeView() }
            Tab("Account", systemImage: "person.crop.circle") { ProfileHomeView() }
        }
        .tint(.phBrand)
        .environment(providerStore)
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
            Tab("Reports", systemImage: "flag") { TabPlaceholder(title: "Reports", systemImage: "flag") }
            Tab("Users", systemImage: "person.3") { TabPlaceholder(title: "Users", systemImage: "person.3") }
            Tab("Log", systemImage: "clock.arrow.circlepath") { TabPlaceholder(title: "Log", systemImage: "clock.arrow.circlepath") }
        }
        .tint(.phBrand)
    }
}

#Preview("Explorer") { RoleTabView(role: .explorer).environment(SessionStore()) }
#Preview("Admin") { RoleTabView(role: .admin).environment(SessionStore()) }
