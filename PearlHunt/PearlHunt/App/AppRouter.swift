import SwiftUI

/// Decides which part of the app to show:
/// splash while loading → signed-out screens → the tab bar for the user's role.
struct AppRouter: View {
    @Environment(SessionStore.self) private var session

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
            }
        }
        .animation(.smooth(duration: 0.35), value: session.stateKey)
    }
}

#Preview {
    AppRouter()
        .environment(SessionStore())
}
