import SwiftUI
import FirebaseAuth

/// Decides which part of the app to show:
/// splash while loading → signed-out screens → email verification (F5) → the tab bar for the user's role.
struct AppRouter: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    /// Reviews, replies and reports (F7), shared by the Explorer, Provider and Admin screens.
    /// Saved in Firestore (`reviews`, `reviewReports`); photos go to Cloudinary.
    @State private var reviewsStore = ReviewsStore(usesFirebase: true)

    /// F5: just signed up and the email isn't verified yet.
    /// Only right after sign-up — logging in to an existing account never shows the verify screen.
    private var needsEmailVerification: Bool {
        guard SignUpVerification.isPending else { return false }
        guard let user = Auth.auth().currentUser, !user.isEmailVerified else {
            SignUpVerification.isPending = false     // verified — done
            return false
        }
        #if DEBUG
        // Test accounts (debug builds only) use made-up emails, so they skip verification.
        if DevTestAccounts.isTestEmail(user.email) || DevTestAccounts.isDemoEmail(user.email) { return false }
        #endif
        return true
    }

    /// F5: a provider whose business hasn't been approved yet (older accounts without a status count as approved).
    private func needsProviderApproval(_ user: AppUser) -> Bool {
        #if DEBUG
        if DevTestAccounts.isTestEmail(user.email) { return false }
        #endif
        return user.needsProviderApproval
    }

    var body: some View {
        ZStack {
            switch session.state {
            case .loading:
                SplashView()
            case .signedOut:
                // F5 (Hadi): log in / sign up with password reset and friendly errors.
                SimpleAuthView()
                    .phAdaptiveWidth(560)
            case .signedIn(let user):
                // F9: an admin suspended this account (admins themselves are never stopped).
                if user.isSuspended && user.role != .admin {
                    SuspendedAccountView(user: user)
                        .phAdaptiveWidth(560)
                // F5 (Hadi): new accounts verify their email once, right after signing up.
                } else if needsEmailVerification {
                    VerificationPendingView()
                        .phAdaptiveWidth(560)
                } else if needsProviderApproval(user) {
                    // F5: providers wait for an admin to approve their business (F9 approves).
                    ProviderPendingView()
                        .phAdaptiveWidth(560)
                        .environment(reviewsStore)
                } else {
                    RoleTabView(role: user.role)
                        .environment(reviewsStore)
                }
            }
        }
        .animation(.smooth(duration: 0.35), value: session.stateKey)
        // F5: when the user comes back to the app (e.g. after tapping the email link), re-check verification.
        .onChange(of: scenePhase) { _, newPhase in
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
