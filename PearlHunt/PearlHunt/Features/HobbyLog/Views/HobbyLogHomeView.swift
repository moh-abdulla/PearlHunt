import SwiftUI

/// F4 · Hobby Log & Achievement Badges — Mohamed Abdulla
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct HobbyLogHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Hobby Log", systemImage: "book.closed")
    }
}

#Preview {
    HobbyLogHomeView()
        .environment(SessionStore())
}
