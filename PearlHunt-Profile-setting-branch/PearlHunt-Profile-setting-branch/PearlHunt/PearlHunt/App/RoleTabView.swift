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
    var body: some View {
        TabView {
            Tab("Discover", systemImage: "safari") { DiscoveryHomeView() }
            Tab("Map", systemImage: "map") { TabPlaceholder(title: "Map", systemImage: "map") }
            Tab("Feed", systemImage: "person.2") { SocialHomeView() }
            // TEMP (F6 · Hadi): lets Explorers use messaging until F8 (Ali) adds
            // "Feed | Messages" to the Community screen. Remove this line then.
            Tab("Messages", systemImage: "bubble.left.and.bubble.right") { MessagingHomeView() }
            Tab("Profile", systemImage: "person.crop.circle") { ProfileHomeView() }   // includes Hobby Log
        }
        .tint(.phBrand)
    }
}

struct ProviderTabs: View {
    var body: some View {
        TabView {
            Tab("Dashboard", systemImage: "square.grid.2x2") { ProviderListingsHomeView() }
            Tab("Calendar", systemImage: "calendar") { TabPlaceholder(title: "Calendar", systemImage: "calendar") }
            Tab("Reviews", systemImage: "star.bubble") { ReviewsHomeView() }
            Tab("Account", systemImage: "person.crop.circle") { ProfileHomeView() }
        }
        .tint(.phBrand)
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
