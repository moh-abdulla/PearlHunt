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

            Tab("Discover", systemImage: "safari") {
                DiscoveryHomeView()
            }

            Tab("Map", systemImage: "map") { TabPlaceholder(title: "Map", systemImage: "map") }
            Tab("Feed", systemImage: "person.2") { SocialHomeView() }
            Tab("Profile", systemImage: "person.crop.circle") { ProfileHomeView() }   // includes Hobby Log
        }
        .tint(.phBrand)
    }
}

struct ProviderTabs: View {

    @Environment(SessionStore.self)
        private var session

        @Environment(ReviewsStore.self)
        private var reviewsStore

        @State private var selectedTab = 0

        @State private var reviewsViewModel =
            ReviewsViewModel()

    var body: some View {

        VStack(spacing: 0) {

            Group {
                switch selectedTab {
                case 0:
                    ProviderListingsHomeView()
                case 1:
                    TabPlaceholder(title: "Calendar",systemImage: "calendar")
                case 2:
                    ReviewsHomeView(viewModel: reviewsViewModel)
                case 3:
                    ProfileHomeView()
                default:
                    ProviderListingsHomeView()
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )

            HStack(spacing: 2) {
                tabButton("Dashboard", icon: "square.grid.2x2", index: 0)
                tabButton("Calendar", icon: "calendar", index: 1)
                tabButton("Reviews", icon: "star", index: 2)
                tabButton( "Account", icon: "person", index: 3)
            }
            .padding(6)
            .frame(height: 64)
            .background(Color.phSurface)
            .clipShape(Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(
                        Color.phLine,
                        lineWidth: 1
                    )
            }
            .shadow(
                color: .black.opacity(0.16),
                radius: 15,
                y: 10
            )
            .padding(.horizontal, 16)
            .padding(.bottom, 4)
        }
        .phScreenBackground()
        .tint(.phBrand)
        .task(id: session.stateKey) {

            let actor: ReviewActor?

            if let user = session.currentUser,
               let id = user.id {

                actor = ReviewActor(
                    id: id,
                    name: user.fullName,
                    role: user.role
                )

            } else {

                actor = nil
            }

            reviewsViewModel.configure(
                store: reviewsStore,
                actor: actor
            )
        }
    }

    private func tabButton(
        _ title: String,
        icon: String,
        index: Int
    ) -> some View {

        Button {
            selectedTab = index
        } label: {

            VStack(spacing: 2) {

                Image(systemName: icon)
                    .font(.system(size: 20))

                Text(title)
                    .font(.system(
                        size: 12,
                        weight: .medium,
                        design: .rounded
                    ))
            }
            .foregroundStyle(
                selectedTab == index
                    ? Color.phBrand
                    : Color.phInk2
            )
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .background(
                selectedTab == index
                    ? Color.phBrandTint
                    : Color.clear,
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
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
