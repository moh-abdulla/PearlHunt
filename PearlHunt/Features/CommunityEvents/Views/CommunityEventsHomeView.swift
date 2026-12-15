import SwiftUI

/// F10 · Community Events & Badges — Ali Mohsin
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct CommunityEventsHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Events", systemImage: "calendar.badge.plus")
    }
}

#Preview {
    CommunityEventsHomeView()
        .environment(SessionStore())
}
