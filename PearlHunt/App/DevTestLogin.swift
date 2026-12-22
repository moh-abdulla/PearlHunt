#if DEBUG
import SwiftUI
import FirebaseAuth

// DEBUG BUILDS ONLY — none of this exists in a Release / TestFlight build.
//
// One-tap test accounts for each role, so you can see every tab bar and screen.
// They are real Firebase accounts (made automatically the first time you tap a role),
// so messaging between roles works too. They skip email verification.

enum DevTestAccounts {
    static let password = "PearlHuntTest123"
    static let domain = "pearlhunt.test"

    static func email(for role: UserRole) -> String { "test.\(role.rawValue)@\(domain)" }

    static func name(for role: UserRole) -> String {
        switch role {
        case .explorer: "Test Explorer"
        case .provider: "Test Provider"
        case .host: "Test Host"
        case .admin: "Test Admin"
        }
    }

    static func icon(for role: UserRole) -> String {
        switch role {
        case .explorer: "safari"
        case .provider: "storefront"
        case .host: "calendar.badge.plus"
        case .admin: "checkmark.shield"
        }
    }

    static func isTestEmail(_ email: String?) -> Bool {
        email?.hasSuffix("@\(domain)") ?? false
    }

    /// Signs in as the test account for `role`, creating it (and its `users/{uid}` profile) if needed.
    @MainActor
    static func signIn(as role: UserRole, session: SessionStore) async throws {
        let email = email(for: role)

        if Auth.auth().currentUser != nil {
            try? Auth.auth().signOut()
        }

        let uid: String
        do {
            uid = try await Auth.auth().signIn(withEmail: email, password: password).user.uid
        } catch {
            // First time: the account doesn't exist yet, so make it.
            // (Firebase may say "user not found" or "invalid credential" for a missing account.)
            do {
                uid = try await Auth.auth().createUser(withEmail: email, password: password).user.uid
            } catch {
                let code = AuthErrorCode(rawValue: (error as NSError).code)
                if code == .emailAlreadyInUse {
                    throw DevLoginError.passwordChanged(email)
                }
                throw error
            }
        }

        // Make sure the profile exists with the right role (it may be missing the first time).
        let userService = UserService()
        let existing = try? await userService.fetchUser(uid: uid)
        if existing == nil || existing?.role != role {
            let user = AppUser(id: nil, fullName: name(for: role), email: email, role: role,
                               bio: "Test account", photoURL: nil, createdAt: .now)
            try await userService.createUser(user, uid: uid)
        }

        // The sign-in listener may have run before the profile was written, so load it again.
        await session.refreshUser()
    }
}

enum DevLoginError: LocalizedError {
    case passwordChanged(String)

    var errorDescription: String? {
        switch self {
        case .passwordChanged(let email):
            "\(email) already exists with a different password. Delete it in Firebase Console → Authentication and try again."
        }
    }
}

/// Shown at the bottom of the log in screen.
struct DevLoginPanel: View {
    @Environment(SessionStore.self) private var session
    @State private var busyRole: UserRole?
    @State private var errorMessage: String?

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "hammer")
                Text("Test login · debug builds only")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(UserRole.allCases) { role in
                    Button {
                        signIn(as: role)
                    } label: {
                        HStack(spacing: 8) {
                            if busyRole == role {
                                ProgressView()
                            } else {
                                Image(systemName: DevTestAccounts.icon(for: role))
                            }
                            Text(role.displayName)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color(UIColor.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                            .foregroundStyle(Color.secondary.opacity(0.5)))
                    }
                    .buttonStyle(.plain)
                    .disabled(busyRole != nil)
                    .accessibilityLabel("Log in as test \(role.displayName)")
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(Color.red)
            }
        }
        .padding(14)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func signIn(as role: UserRole) {
        busyRole = role
        errorMessage = nil
        Task {
            do {
                try await DevTestAccounts.signIn(as: role, session: session)
            } catch {
                errorMessage = error.localizedDescription
            }
            busyRole = nil
        }
    }
}

/// Small floating "Test" button shown on every screen while signed in with a test account,
/// so you can jump to another role (Admin has no Account tab to log out from).
struct DevRoleSwitcher: View {
    @Environment(SessionStore.self) private var session
    @State private var showMenu = false
    @State private var isSwitching = false
    @State private var errorMessage: String?

    var body: some View {
        Button {
            showMenu = true
        } label: {
            HStack(spacing: 4) {
                if isSwitching {
                    ProgressView().controlSize(.mini).tint(.white)
                } else {
                    Image(systemName: "arrow.triangle.2.circlepath")
                }
                Text(session.currentUser?.role.displayName ?? "Test")
                    .lineLimit(1)
            }
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.75), in: Capsule())
        }
        .accessibilityLabel("Switch test role")
        .confirmationDialog("Switch test role", isPresented: $showMenu, titleVisibility: .visible) {
            ForEach(UserRole.allCases) { role in
                Button(role == session.currentUser?.role ? "\(role.displayName) (current)" : role.displayName) {
                    switchTo(role)
                }
            }
            Button("Log out", role: .destructive) {
                session.signOut()
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Couldn't switch", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func switchTo(_ role: UserRole) {
        guard role != session.currentUser?.role else { return }
        isSwitching = true
        Task {
            do {
                try await DevTestAccounts.signIn(as: role, session: session)
            } catch {
                errorMessage = error.localizedDescription
            }
            isSwitching = false
        }
    }
}
#endif
