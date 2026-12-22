import SwiftUI
import FirebaseAuth

/// Prototype: Login_Hadi_202402220 + LoginError_Hadi_202402220
struct LogInView: View {
    @Binding var path: [AuthRoute]
    @Environment(SessionStore.self) private var session

    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage: String?
    @State private var isLoading = false

    private let authService = AuthService()
    private var canSubmit: Bool { !email.trimmingCharacters(in: .whitespaces).isEmpty && !password.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                PearlMark(size: 56)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Welcome back").font(.phTitle1).foregroundStyle(Color.phInk)
                    Text("Log in to continue your hobby journey.").font(.phSubhead).foregroundStyle(Color.phInk2)
                }

                PHTextField("Email", text: $email, systemImage: "envelope", prompt: "you@email.com",
                            keyboard: .emailAddress, contentType: .emailAddress)
                    .submitLabel(.next)

                PHTextField("Password", text: $password, systemImage: "lock", prompt: "Your password",
                            isSecure: true, contentType: .password,
                            error: errorMessage == nil ? nil : "")
                    .submitLabel(.go)
                    .onSubmit { Task { await logIn() } }

                if let errorMessage {
                    MessageBanner(text: errorMessage, style: .error)
                }

                HStack {
                    Spacer()
                    Button("Forgot password?") {
                        path.append(.forgotPassword(email.trimmingCharacters(in: .whitespaces)))
                    }
                    .font(.phCallout)
                    .foregroundStyle(Color.phBrand)
                    .frame(minHeight: 44)
                }

                #if DEBUG
                DevLoginPanel()
                #endif
            }
            .padding(PHSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.xs) {
                PHButton("Log in", isLoading: isLoading) { Task { await logIn() } }
                    .disabled(!canSubmit || isLoading)
                HStack(spacing: 4) {
                    Text("New here?").foregroundStyle(Color.phInk2)
                    Button("Sign up") {
                        path = [.signUp]
                    }
                    .foregroundStyle(Color.phBrand)
                    .frame(minHeight: 44)
                }
                .font(.phCallout)
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.xs)
            .background(Color.phBackground)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func logIn() async {
        guard canSubmit, !isLoading else { return }
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            try await authService.signIn(email: email.trimmingCharacters(in: .whitespaces), password: password)
            await session.refreshUser()
        } catch {
            // Firebase often reports a wrong password or unknown email as "invalid credential".
            let code = AuthErrorCode(rawValue: (error as NSError).code)
            if code == .invalidCredential || code == .wrongPassword || code == .userNotFound {
                errorMessage = "Incorrect email or password. Please try again."
            } else {
                errorMessage = error.friendlyMessage
            }
        }
    }
}
