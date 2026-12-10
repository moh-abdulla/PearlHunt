import SwiftUI

/// F9 · Admin Approval & Moderation — Ali Mohsin
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct AdminHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Admin", systemImage: "chart.bar")
    }
}

#Preview {
    AdminHomeView()
        .environment(SessionStore())
}
