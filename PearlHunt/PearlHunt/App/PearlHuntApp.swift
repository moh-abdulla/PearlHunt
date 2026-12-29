import SwiftUI
import FirebaseCore

@main
struct PearlHuntApp: App {
    @State private var session: SessionStore
    /// F5 (Hadi): Light / Dark / System theme from Settings → Appearance.
    @State private var themeManager = ThemeManager()

    init() {
        // Firebase must be configured before anything touches Auth or Firestore.
        FirebaseApp.configure()
        _session = State(initialValue: SessionStore())
    }

    var body: some Scene {
        WindowGroup {
            AppRouter()
                .environment(session)
                .environment(themeManager)
                .tint(.phBrand)
                // F5: apply the saved theme when the app opens; changes apply instantly through ThemeManager.
                .onAppear { themeManager.apply() }
                // F5 · Accessibility: app-wide text size and reduce motion.
                .modifier(AppAccessibilityModifier(themeManager: themeManager))
                .task { session.start() }
        }
    }
}
