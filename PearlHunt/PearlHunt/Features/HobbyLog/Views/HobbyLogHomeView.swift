import SwiftUI

/// F4 · Hobby Log & Achievement Badges — Mohamed Abdulla
/// Shown inside the Profile tab (explorers only), under the "Hobby Log" section.
/// Don't add a NavigationStack here — Profile already provides one.
struct HobbyLogHomeView: View {
    var body: some View {
        PlaceholderContent(systemImage: "book.closed")
    }
}

#Preview {
    NavigationStack { HobbyLogHomeView() }
        .environment(SessionStore())
}
