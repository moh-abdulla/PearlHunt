import SwiftUI

/// F5 · Authentication & Profile Settings — Hadi Abbas
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct ProfileHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Profile", systemImage: "person.crop.circle")
    }
}

#Preview {
    ProfileHomeView()
        .environment(SessionStore())
}
