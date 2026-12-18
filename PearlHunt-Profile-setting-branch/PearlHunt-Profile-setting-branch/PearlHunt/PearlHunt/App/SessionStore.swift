import Foundation
import FirebaseAuth
import Observation

/// The single source of truth for "who is signed in".
/// Read it in any screen with `@Environment(SessionStore.self) private var session`,
/// then use `session.currentUser`.
@MainActor
@Observable
final class SessionStore {
    enum State {
        case loading
        case signedOut
        case signedIn(AppUser)
    }

    private(set) var state: State = .loading

    /// The signed-in user's profile, or nil when signed out.
    var currentUser: AppUser? {
        if case .signedIn(let user) = state { return user }
        return nil
    }

    /// A simple value SwiftUI can animate on when the state changes.
    var stateKey: String {
        switch state {
        case .loading: "loading"
        case .signedOut: "signedOut"
        case .signedIn(let user): "signedIn-\(user.id ?? "")-\(user.role.rawValue)"
        }
    }

    private let userService = UserService()
    @ObservationIgnored private var listenerHandle: AuthStateDidChangeListenerHandle?

    /// Starts listening to Firebase Auth. Whenever someone signs in or out
    /// (from any screen), the state updates and the app switches screens.
    func start() {
        guard listenerHandle == nil else { return }
        listenerHandle = Auth.auth().addStateDidChangeListener { [weak self] _, firebaseUser in
            guard let self else { return }
            let uid = firebaseUser?.uid
            let email = firebaseUser?.email ?? ""
            let name = firebaseUser?.displayName ?? ""
            Task { @MainActor in
                await self.loadProfile(uid: uid, email: email, displayName: name)
            }
        }
    }

    private func loadProfile(uid: String?, email: String, displayName: String) async {
        guard let uid else {
            state = .signedOut
            return
        }
        if let user = try? await userService.fetchUser(uid: uid) {
            state = .signedIn(user)
        } else {
            // Signed in, but the profile document isn't there (yet).
            // Fall back to a basic explorer so the app can still open.
            state = .signedIn(AppUser(id: uid, fullName: displayName, email: email,
                                      role: .explorer, photoURL: nil, createdAt: .now))
        }
    }

    /// Re-reads the profile from Firestore, e.g. after it was edited.
    func refreshUser() async {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        let user = Auth.auth().currentUser
        await loadProfile(uid: uid, email: user?.email ?? "", displayName: user?.displayName ?? "")
    }

    func signOut() {
        try? Auth.auth().signOut()
        state = .signedOut
    }
}
