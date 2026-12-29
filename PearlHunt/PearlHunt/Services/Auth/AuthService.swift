import Foundation
import FirebaseAuth

struct AuthService {
    private let userService = UserService()

    func signIn(email: String, password: String) async throws {
        _ = try await Auth.auth().signIn(withEmail: email, password: password)
    }

    func signUp(fullName: String, email: String, password: String, role: UserRole) async throws {
        let result = try await Auth.auth().createUser(withEmail: email, password: password)
        
        let user = AppUser(
            id: nil,
            fullName: fullName,
            email: email,
            role: role,
            bio: nil,
            photoURL: nil,
            createdAt: .now
        )
        try await userService.createUser(user, uid: result.user.uid)
        
        // Sends the verification email via Firebase Cloud
        try await result.user.sendEmailVerification()
    }
    
    /// F5 sign-up flow: creates the Firebase account and the full `users/{uid}` profile in one go
    /// (role, bio, hobbies, photo, provider details), then sends the verification email.
    func signUp(profile: AppUser, password: String) async throws {
        let result = try await Auth.auth().createUser(withEmail: profile.email, password: password)
        var user = profile
        user.id = nil
        try await userService.createUser(user, uid: result.user.uid)
        try await result.user.sendEmailVerification()
    }

    func resetPassword(email: String) async throws {
        try await Auth.auth().sendPasswordReset(withEmail: email)
    }
}

// MARK: - Friendly Error Handling
extension Error {
    var friendlyMessage: String {
        let nsError = self as NSError
        guard let errorCode = AuthErrorCode(rawValue: nsError.code) else {
            return self.localizedDescription
        }
        switch errorCode {
        case .invalidEmail: return "The email address is badly formatted."
        case .emailAlreadyInUse: return "This email is already registered. Try logging in instead."
        case .weakPassword: return "Your password is too weak. It must be at least 6 characters."
        case .userNotFound: return "No account found with this email."
        case .wrongPassword: return "Incorrect password. Please try again."
        case .networkError: return "Network error. Please check your internet connection."
        case .tooManyRequests: return "Too many attempts. Please wait a moment and try again."
        case .operationNotAllowed: return "Email/Password sign-in is not enabled in Firebase Console."
        default: return self.localizedDescription
        }
    }
}
