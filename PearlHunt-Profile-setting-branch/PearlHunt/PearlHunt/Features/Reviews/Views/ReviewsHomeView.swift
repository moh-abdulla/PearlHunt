import SwiftUI

/// F7 · Reviews, Ratings & Reporting — Ali Khamis
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct ReviewsHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Reviews", systemImage: "star.bubble")
    }
}

#Preview {
    ReviewsHomeView()
        .environment(SessionStore())
}
