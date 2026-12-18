import SwiftUI

struct SimpleAuthView: View {
    enum Mode: String, CaseIterable { case logIn = "Log in", signUp = "Sign up" }

    @Environment(SessionStore.self) private var session
    @State private var mode: Mode = .logIn
    @State private var fullName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var role: UserRole = .explorer
    @State private var errorMessage: String?
    @State private var isLoading = false
    
    @State private var isResettingPassword = false
    @State private var resetSuccessMessage: String?

    private let authService = AuthService()

    var body: some View {
        ScrollView {
            VStack(spacing: PHSpacing.l) {
                VStack(spacing: PHSpacing.s) {
                    PearlMark(size: 80)
                    PearlWordmark(size: 30)
                }
                .padding(.top, PHSpacing.xxl)

                Picker("Mode", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)

                if let errorMessage {
                    MessageBanner(text: errorMessage, style: .error)
                }
                if let resetSuccessMessage {
                    MessageBanner(text: resetSuccessMessage, style: .success)
                }

                VStack(spacing: PHSpacing.m) {
                    if mode == .signUp {
                        PHTextField("Username", text: $fullName, systemImage: "person", prompt: "e.g. sara_potter")
                    }
                    
                    PHTextField("Email", text: $email, systemImage: "envelope", prompt: "you@email.com",
                                keyboard: .emailAddress, contentType: .emailAddress)
                    
                    VStack(alignment: .trailing, spacing: 8) {
                        PHTextField("Password", text: $password, systemImage: "lock", prompt: "6+ characters",
                                    isSecure: true, contentType: mode == .logIn ? .password : .newPassword)
                        
                        if mode == .signUp {
                            PHTextField("Confirm Password", text: $confirmPassword, systemImage: "lock.fill", prompt: "Re-enter password",
                                        isSecure: true, contentType: .newPassword)
                        }
                        
                        if mode == .logIn {
                            Button(action: {
                                Task { await forgotPassword() }
                            }) {
                                if isResettingPassword {
                                    ProgressView().tint(.phInk2)
                                } else {
                                    Text("Forgot password?")
                                        .font(.footnote)
                                        .fontWeight(.medium)
                                        .foregroundColor(.phInk2)
                                }
                            }
                        }
                    }

                    if mode == .signUp {
                        HStack {
                            Text("Role").font(.phCallout).foregroundStyle(Color.phInk2)
                            Spacer()
                            Picker("Role", selection: $role) {
                                ForEach(UserRole.allCases) { Text($0.displayName).tag($0) }
                            }
                            .tint(.phInk)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
                    }
                }

                PHButton(mode.rawValue, isLoading: isLoading) {
                    Task { await submit() }
                }
                .padding(.top, PHSpacing.s)
            }
            .padding(PHSpacing.l)
            .animation(.snappy, value: mode)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
    }

    private func submit() async {
        errorMessage = nil
        resetSuccessMessage = nil
        
        if mode == .signUp && password != confirmPassword {
            errorMessage = "Passwords do not match. Please try again."
            return
        }
        
        isLoading = true
        defer { isLoading = false }
        
        do {
            switch mode {
            case .logIn:
                try await authService.signIn(email: email, password: password)
                await session.refreshUser() // Load user from Firestore
            case .signUp:
                try await authService.signUp(fullName: fullName, email: email, password: password, role: role)
                await session.refreshUser() // Load user from Firestore
                resetSuccessMessage = "Account created! Please check your email for a verification link."
            }
        } catch {
            errorMessage = error.friendlyMessage
        }
    }
    
    private func forgotPassword() async {
        errorMessage = nil
        resetSuccessMessage = nil
        
        guard !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            errorMessage = "Please enter your email address first."
            return
        }
        
        isResettingPassword = true
        defer { isResettingPassword = false }
        
        do {
            try await authService.resetPassword(email: email)
            resetSuccessMessage = "A password reset link has been sent to your email."
        } catch {
            errorMessage = error.friendlyMessage
        }
    }
}

#Preview {
    SimpleAuthView()
        .environment(SessionStore())
}
