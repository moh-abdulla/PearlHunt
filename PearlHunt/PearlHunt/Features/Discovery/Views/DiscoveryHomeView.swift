import SwiftUI

/// F1 · Discovery Search & Location Map — Jassim Thamer
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct DiscoveryHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Discover", systemImage: "safari")
    }
}

#Preview {
    DiscoveryHomeView()
        .environment(SessionStore())
}
