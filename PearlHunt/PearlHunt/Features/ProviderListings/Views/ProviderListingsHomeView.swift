import SwiftUI

/// F2 · Provider Listing & Event Calendar — Jassim Thamer
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct ProviderListingsHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Dashboard", systemImage: "square.grid.2x2")
    }
}

#Preview {
    ProviderListingsHomeView()
        .environment(SessionStore())
}
