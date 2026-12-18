import SwiftUI
import FirebaseCore

@main
struct PearlHuntApp: App {
    @State private var session: SessionStore
    @State private var themeManager = ThemeManager() // <--- Changed to @State

    init() {
        FirebaseApp.configure()
        _session = State(initialValue: SessionStore())
    }

    var body: some Scene {
        WindowGroup {
            AppRouter()
                .environment(session)
                .environment(themeManager) // <--- Changed to .environment
                .tint(.phBrand)
                .preferredColorScheme(themeManager.preferredColorScheme)
                .task { session.start() }
        }
    }
}
