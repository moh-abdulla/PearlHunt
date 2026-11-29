import Foundation
import FirebaseAuth

/// Basic Firebase sign-in and sign-up, so everyone can log in while building their feature.
/// F5 (Hadi) extends this: email verification, password reset, friendlier errors, etc.
struct AuthService {
    private let userService = UserService()

    func signIn(email: String, password: String) async throws {
        _ = try await Auth.auth().signIn(withEmail: email, password: password)
    }

    /// Creates the Firebase account and the matching `users/{uid}` document.
    func signUp(fullName: String, email: String, password: String, role: UserRole) async throws {
        let result = try await Auth.auth().createUser(withEmail: email, password: password)
        let user = AppUser(id: nil, fullName: fullName, email: email, role: role, photoURL: nil, createdAt: .now)
        try await userService.createUser(user, uid: result.user.uid)
    }
}
