import SwiftUI
import FirebaseAuth

/// Prototype: Login_Hadi_202402220 + LoginError_Hadi_202402220
/// People can log in with their email OR their username (looked up in `usernames/{username}`).
///
/// Follows the iOS Human Interface Guidelines for sign-in:
/// - The account field is marked as a username so Password AutoFill and the keychain offer saved logins
///   (email keyboard, no autocapitalisation/autocorrect).
/// - The keyboard's return key says "Next" on the email (moves to the password) and "Go" on the password (logs in).
/// - The email field is focused when the screen opens; tapping outside or scrolling dismisses the keyboard.
/// - Errors appear next to the fields, are announced by VoiceOver and give a gentle error haptic.
/// - While logging in, the button shows a spinner and the form can't be edited.
/// - Dynamic Type text styles, 44 pt tap targets, and a header trait on the title for VoiceOver.
struct LogInView: View {
    @Binding var path: [AuthRoute]
    @Environment(SessionStore.self) private var session

    private enum Field: Hashable { case email, password }

    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var errorCount = 0           // drives the error haptic
    @State private var isLoading = false
    @FocusState private var focus: Field?

    private let authService = AuthService()
    private var trimmedEmail: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSubmit: Bool { !trimmedEmail.isEmpty && !password.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                PearlMark(size: 56)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Welcome back")
                        .font(.phTitle1)
                        .foregroundStyle(Color.phInk)
                        .accessibilityAddTraits(.isHeader)
                    Text("Log in to continue your hobby journey.")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                }

                AuthFormField(label: "Email or username", text: $email, systemImage: "person",
                              prompt: "you@email.com or username", keyboard: .emailAddress, contentType: .username,
                              submitLabel: .next, error: errorMessage == nil ? nil : "",
                              focus: $focus, field: .email) {
                    focus = .password
                }

                AuthFormField(label: "Password", text: $password, systemImage: "lock",
                              prompt: "Your password", isSecure: true, contentType: .password,
                              submitLabel: .go, error: errorMessage,
                              focus: $focus, field: .password) {
                    Task { await logIn() }
                }

                HStack {
                    Spacer()
                    Button("Forgot password?") {
                        // The reset screen needs an email, so only pass it on if they typed one.
                        path.append(.forgotPassword(trimmedEmail.contains("@") ? trimmedEmail : ""))
                    }
                    .font(.phCallout)
                    .foregroundStyle(Color.phBrand)
                    .frame(minHeight: 44)
                }

                OrDivider()

                AppleSignInButton { message in showError(message) }

            }
            .padding(PHSpacing.l)
            .disabled(isLoading)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.xs) {
                PHButton("Log in", isLoading: isLoading) { Task { await logIn() } }
                    .disabled(!canSubmit || isLoading)
                HStack(spacing: 4) {
                    Text("New here?").foregroundStyle(Color.phInk2)
                    Button("Sign up") { path = [.signUp] }
                        .foregroundStyle(Color.phBrand)
                        .frame(minHeight: 44)
                }
                .font(.phCallout)
                .disabled(isLoading)
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.xs)
            .background(Color.phBackground)
        }
        .navigationTitle("Log in")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.error, trigger: errorCount)
        .onChange(of: email) { errorMessage = nil }
        .onChange(of: password) { errorMessage = nil }
        .task {
            // Put the cursor in the email field so the person can start typing straight away.
            try? await Task.sleep(for: .milliseconds(400))
            if email.isEmpty { focus = .email }
        }
    }

    private func logIn() async {
        guard canSubmit, !isLoading else { return }
        focus = nil
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            // Typed a username? Find the email that belongs to it first.
            var loginEmail = trimmedEmail
            if !trimmedEmail.contains("@") {
                guard let found = try await UsernameService().email(for: UsernameService.normalize(trimmedEmail)) else {
                    showError("Incorrect username or password. Please try again.")
                    return
                }
                loginEmail = found
            }
            SignUpVerification.isPending = false   // logging in never shows the verify-email screen
            try await authService.signIn(email: loginEmail, password: password)
            await session.refreshUser()
        } catch {
            // Firebase often reports a wrong password or unknown email as "invalid credential".
            let code = AuthErrorCode(rawValue: (error as NSError).code)
            if code == .invalidCredential || code == .wrongPassword || code == .userNotFound {
                showError(trimmedEmail.contains("@")
                          ? "Incorrect email or password. Please try again."
                          : "Incorrect username or password. Please try again.")
            } else {
                showError(error.friendlyMessage)
            }
        }
    }

    private func showError(_ message: String) {
        errorMessage = message
        errorCount += 1
        AccessibilityNotification.Announcement(message).post()
        focus = .password
    }
}
