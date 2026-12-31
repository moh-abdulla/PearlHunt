import SwiftUI
import AuthenticationServices
import CryptoKit
import FirebaseAuth

/// F5 · Continue with Apple — Hadi Abbas
/// Apple's own "Continue with Apple" button (black in light mode, white in dark mode, as Apple's
/// guidelines require), signed in through Firebase Auth.
///
/// - Returning Apple users go straight into the app.
/// - First-time Apple users have no profile yet, so AppRouter shows Account type → Set up your profile.
///
/// Needs: Xcode → Signing & Capabilities → "+ Capability" → Sign in with Apple,
/// and Firebase console → Authentication → Sign-in method → Apple → Enable.
struct AppleSignInButton: View {
    /// Called with a friendly message if something goes wrong (not when the person cancels).
    var onError: (String) -> Void = { _ in }

    @Environment(\.colorScheme) private var colorScheme
    @State private var currentNonce: String?
    @State private var isWorking = false

    var body: some View {
        SignInWithAppleButton(.continue) { request in
            let nonce = AppleNonce.random()
            currentNonce = nonce
            request.requestedScopes = [.fullName, .email]
            request.nonce = AppleNonce.sha256(nonce)
        } onCompletion: { result in
            Task { await handle(result) }
        }
        .signInWithAppleButtonStyle(colorScheme == .dark ? .white : .black)
        .frame(maxWidth: .infinity, minHeight: 52, maxHeight: 52)   // same height as PHButton
        .clipShape(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .disabled(isWorking)
        .opacity(isWorking ? 0.6 : 1)
        .overlay {
            if isWorking { ProgressView().tint(colorScheme == .dark ? .black : .white) }
        }
        .accessibilityHint("Uses your Apple Account to log in or create a PearlHunt account")
    }

    private func handle(_ result: Result<ASAuthorization, Error>) async {
        switch result {
        case .failure(let error):
            // Closing Apple's sheet isn't an error.
            if let appleError = error as? ASAuthorizationError, appleError.code == .canceled { return }
            onError("Couldn't continue with Apple. Please try again.")

        case .success(let authorization):
            guard let appleCredential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let nonce = currentNonce,
                  let tokenData = appleCredential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                onError("Couldn't continue with Apple. Please try again.")
                return
            }
            isWorking = true
            defer { isWorking = false }
            // Apple only shares the person's name the first time, so pass it to Firebase now.
            let credential = OAuthProvider.appleCredential(withIDToken: idToken,
                                                           rawNonce: nonce,
                                                           fullName: appleCredential.fullName)
            do {
                SignUpVerification.isPending = false   // Apple has already checked the email
                try await Auth.auth().signIn(with: credential)
                // SessionStore notices the sign-in and AppRouter shows the right screen.
            } catch {
                onError(error.friendlyMessage)
            }
        }
    }
}

/// The one-time code Apple and Firebase use to check the sign-in really came from this app.
enum AppleNonce {
    static func random(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var bytes = [UInt8](repeating: 0, count: length)
        if SecRandomCopyBytes(kSecRandomDefault, length, &bytes) != errSecSuccess {
            // Very unlikely; fall back to Swift's random generator.
            return String((0..<length).map { _ in charset.randomElement()! })
        }
        return String(bytes.map { charset[Int($0) % charset.count] })
    }

    static func sha256(_ input: String) -> String {
        SHA256.hash(data: Data(input.utf8)).map { String(format: "%02x", $0) }.joined()
    }
}

/// "or" with a line on each side, between Apple and the email options.
struct OrDivider: View {
    var body: some View {
        HStack(spacing: 12) {
            Rectangle().fill(Color.phLine).frame(height: 1)
            Text("or")
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
            Rectangle().fill(Color.phLine).frame(height: 1)
        }
        .accessibilityHidden(true)
    }
}
