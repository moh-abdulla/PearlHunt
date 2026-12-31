import SwiftUI
import FirebaseAuth

/// F5 · Continue with Apple — Hadi Abbas
/// Shown by AppRouter when someone signs in with Apple for the first time (no profile yet).
/// They still choose an account type and set up their profile, like an email sign-up:
/// Account type → Set up your profile → the app.
/// Their name and email come from Apple, so they skip the Create account screen.
struct AppleAccountSetupView: View {
    @Environment(SessionStore.self) private var session
    @State private var path: [AuthRoute] = []
    @State private var draft = SignUpDraft()

    var body: some View {
        NavigationStack(path: $path) {
            AccountTypeView(path: $path, draft: draft)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        // Changed their mind: sign out and go back to the Landing screen.
                        Button("Cancel") { session.signOut() }
                    }
                }
                .navigationDestination(for: AuthRoute.self) { route in
                    switch route {
                    case .profileSetup: ProfileSetupView(path: $path, draft: draft)
                    default: EmptyView()
                    }
                }
        }
        .tint(Color.phBrand)
        .onAppear(perform: fillFromApple)
    }

    /// Name and email from the Apple Account (the email may be Apple's "Hide My Email" address).
    private func fillFromApple() {
        guard let user = Auth.auth().currentUser else { return }
        if draft.fullName.isEmpty {
            draft.fullName = user.displayName ?? session.currentUser?.fullName ?? ""
        }
        if draft.email.isEmpty {
            draft.email = user.email ?? ""
        }
        draft.acceptedTerms = true   // shown on the Landing screen: "By continuing you agree to…"
    }
}
