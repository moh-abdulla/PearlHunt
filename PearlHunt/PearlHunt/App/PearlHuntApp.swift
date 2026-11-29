import SwiftUI
import FirebaseCore

@main
struct PearlHuntApp: App {
    @State private var session: SessionStore

    init() {
        // Firebase must be configured before anything touches Auth or Firestore.
        FirebaseApp.configure()
        _session = State(initialValue: SessionStore())
    }

    var body: some Scene {
        WindowGroup {
            AppRouter()
                .environment(session)
                .tint(.phBrand)
                .task { session.start() }
        }
    }
}
