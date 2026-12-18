import SwiftUI
import FirebaseAuth

struct AppRouter: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack {
            switch session.state {
            case .loading:
                SplashView()
                
            case .signedOut:
                SimpleAuthView()
                
            case .signedIn(let user):
                if Auth.auth().currentUser?.isEmailVerified == false {
                    VerificationPendingView()
                } else {
                    RoleTabView(role: user.role)
                }
            }
        }
        .animation(.smooth(duration: 0.35), value: session.stateKey)
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                Task {
                    try? await Auth.auth().currentUser?.reload()
                    await session.refreshUser()
                }
            }
        }
    }
}

#Preview {
    AppRouter()
        .environment(SessionStore())
}
