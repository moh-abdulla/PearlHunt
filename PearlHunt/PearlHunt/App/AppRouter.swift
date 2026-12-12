import SwiftUI

/// Decides which part of the app to show:
/// splash while loading → signed-out screens → the tab bar for the user's role.
struct AppRouter: View {
    @Environment(SessionStore.self) private var session
    /// Reviews, replies and reports (F7), shared by the Explorer, Provider and Admin screens.
    /// Saved in Firestore (`reviews`, `reviewReports`); photos go to Cloudinary.
    @State private var reviewsStore = ReviewsStore(usesFirebase: true)

    var body: some View {
        ZStack {
            switch session.state {
            case .loading:
                SplashView()
            case .signedOut:
                // Temporary basic log in / sign up. F5 replaces it with the real screens.
                SimpleAuthView()
            case .signedIn(let user):
                RoleTabView(role: user.role)
                    .environment(reviewsStore)
            }
        }
        .animation(.smooth(duration: 0.35), value: session.stateKey)
    }
}

#Preview {
    AppRouter()
        .environment(SessionStore())
}
