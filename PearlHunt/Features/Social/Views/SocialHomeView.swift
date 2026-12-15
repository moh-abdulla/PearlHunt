import SwiftUI

/// F8 · Social Sharing, Feed & Friends — Ali Khamis
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct SocialHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Feed", systemImage: "person.2")
    }
}

#Preview {
    SocialHomeView()
        .environment(SessionStore())
}
