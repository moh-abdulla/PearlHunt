import SwiftUI
import Observation

/// F5 · Authentication — Hadi Abbas
/// Everything shown while signed out:
/// Landing → Log in (→ Forgot password → Reset link sent)
///         → Create account → Account type → Set up your profile → (verify email, in AppRouter)
/// Kept under the name `SimpleAuthView` because AppRouter shows it.
struct SimpleAuthView: View {
    @State private var path: [AuthRoute] = []
    @State private var draft = SignUpDraft()

    var body: some View {
        NavigationStack(path: $path) {
            LandingView(path: $path)
                .navigationDestination(for: AuthRoute.self) { route in
                    switch route {
                    case .logIn: LogInView(path: $path)
                    case .forgotPassword(let email): ForgotPasswordView(path: $path, email: email)
                    case .resetLinkSent(let email): ResetLinkSentView(path: $path, email: email)
                    case .signUp: SignUpView(path: $path, draft: draft)
                    case .accountType: AccountTypeView(path: $path, draft: draft)
                    case .profileSetup: ProfileSetupView(path: $path, draft: draft)
                    }
                }
        }
        .tint(Color.phBrand)
    }
}

enum AuthRoute: Hashable {
    case logIn
    case forgotPassword(String)
    case resetLinkSent(String)
    case signUp
    case accountType
    case profileSetup
}

/// What the person has typed so far while signing up (shared by the sign-up screens).
@MainActor
@Observable
final class SignUpDraft {
    var fullName = ""
    var username = ""
    var email = ""
    var password = ""
    var acceptedTerms = false
    var role: UserRole = .explorer
    var bio = ""
    var hobbies: Set<String> = []
    var photo: UIImage?
    // Providers only
    var businessName = ""
    var crNumber = ""
    var document: UIImage?

    /// Set when the account couldn't be created because the email is taken (shown on Create account).
    var emailTakenError: String?
    /// Set when the username is already taken (shown on Create account).
    var usernameTakenError: String?

    var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    var trimmedName: String { fullName.trimmingCharacters(in: .whitespacesAndNewlines) }
    var normalizedUsername: String { UsernameService.normalize(username) }
}

/// Password rules + strength meter (Create account, Change password).
enum PasswordStrength: Int {
    case weak, medium, strong

    static func of(_ password: String) -> PasswordStrength {
        let hasLetter = password.rangeOfCharacter(from: .letters) != nil
        let hasNumber = password.rangeOfCharacter(from: .decimalDigits) != nil
        let hasSymbol = password.rangeOfCharacter(from: CharacterSet.alphanumerics.inverted) != nil
        let hasUpper = password.rangeOfCharacter(from: .uppercaseLetters) != nil
        guard password.count >= 8, hasLetter, hasNumber else { return .weak }
        return (password.count >= 10 && (hasSymbol || hasUpper)) ? .strong : .medium
    }

    var label: String {
        switch self {
        case .weak: "Weak"
        case .medium: "Medium"
        case .strong: "Strong"
        }
    }

    var color: Color {
        switch self {
        case .weak: .phBrand
        case .medium: .phWarning
        case .strong: .phSuccess
        }
    }

    static let rule = "Use 8 or more characters with at least one letter and one number."
}

/// Three-segment strength bar with its label.
struct PasswordStrengthMeter: View {
    let password: String

    var body: some View {
        let strength = PasswordStrength.of(password)
        HStack(spacing: 6) {
            ForEach(0..<3) { index in
                Capsule()
                    .fill(index <= strength.rawValue ? strength.color : Color.phLine)
                    .frame(height: 4)
            }
            Text(strength.label)
                .font(.phCaption)
                .foregroundStyle(strength.color)
                .frame(width: 56, alignment: .trailing)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Password strength: \(strength.label)")
    }
}

/// "I agree to the Terms of Use and Privacy Policy" text whose links open the Terms modal.
struct TermsAgreementText: View {
    var prefix = "I agree to the"
    let onOpen: (_ terms: Bool) -> Void

    var body: some View {
        // Markdown links routed to our own sheet instead of a browser.
        Text("\(prefix) [Terms of Use](pearlhunt://terms) and [Privacy Policy](pearlhunt://privacy)")
            .font(.phFootnote)
            .foregroundStyle(Color.phInk2)
            .tint(Color.phBrand)
            .environment(\.openURL, OpenURLAction { url in
                onOpen(url.host() == "terms")
                return .handled
            })
    }
}
