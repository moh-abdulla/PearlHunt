import SwiftUI

/// F9 · Shown instead of the app while an admin has suspended the account.
/// AppRouter checks `AppUser.isSuspended` every time the profile loads (sign-in, and whenever the
/// app comes back to the foreground), so a reinstated or expired suspension lets them straight in.
struct SuspendedAccountView: View {
    @Environment(SessionStore.self) private var session
    let user: AppUser
    @State private var isChecking = false

    var body: some View {
        VStack(spacing: PHSpacing.l) {
            Spacer()
            Image(systemName: "hand.raised.fill")
                .font(.system(size: 40, weight: .semibold))
                .foregroundStyle(Color.phBrand)
                .frame(width: 96, height: 96)
                .background(Color.phBrandTint, in: Circle())
                .accessibilityHidden(true)

            VStack(spacing: PHSpacing.s) {
                Text("Your account is suspended")
                    .font(.phTitle1)
                    .foregroundStyle(Color.phInk)
                    .multilineTextAlignment(.center)
                Text(untilText)
                    .font(.phBody)
                    .foregroundStyle(Color.phInk2)
                    .multilineTextAlignment(.center)
            }

            if let reason = user.suspensionReason, !reason.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("REASON").phOverline()
                    Text(reason).font(.phBody).foregroundStyle(Color.phInk)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .phCard()
            }

            Text("If you think this is a mistake, contact support@pearlhunt.bh and include your account email.")
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)

            Spacer()

            VStack(spacing: 10) {
                PHButton("Check again", kind: .secondary, isLoading: isChecking) {
                    Task {
                        isChecking = true
                        await session.refreshUser()
                        isChecking = false
                    }
                }
                PHButton("Log out", kind: .dark) { session.signOut() }
            }
        }
        .padding(PHSpacing.l)
        .phScreenBackground()
    }

    private var untilText: String {
        if let until = user.suspendedUntil {
            return "You can use PearlHunt again on \(until.formatted(date: .long, time: .shortened))."
        }
        return "An admin suspended your account. You can't use PearlHunt until they reinstate it."
    }
}
