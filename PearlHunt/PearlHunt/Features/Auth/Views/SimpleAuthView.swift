import SwiftUI

/// TEMPORARY basic log in / sign up so the team can test their features.
/// F5 (Hadi) replaces this with the real Landing, Log in and Sign up screens.
struct SimpleAuthView: View {
    enum Mode: String, CaseIterable { case logIn = "Log in", signUp = "Sign up" }

    @Environment(SessionStore.self) private var session
    @State private var mode: Mode = .logIn
    @State private var fullName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var role: UserRole = .explorer
    @State private var errorMessage: String?
    @State private var isLoading = false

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

                VStack(spacing: PHSpacing.m) {
                    if mode == .signUp {
                        PHTextField("Full name", text: $fullName, systemImage: "person", prompt: "Sara Ahmed")
                    }
                    PHTextField("Email", text: $email, systemImage: "envelope", prompt: "you@email.com",
                                keyboard: .emailAddress, contentType: .emailAddress)
                    PHTextField("Password", text: $password, systemImage: "lock", prompt: "6+ characters",
                                isSecure: true, contentType: mode == .logIn ? .password : .newPassword)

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
            }
            .padding(PHSpacing.l)
            .animation(.snappy, value: mode)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
    }

    private func submit() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            switch mode {
            case .logIn:
                try await authService.signIn(email: email, password: password)
            case .signUp:
                try await authService.signUp(fullName: fullName, email: email, password: password, role: role)
                await session.refreshUser()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    SimpleAuthView()
        .environment(SessionStore())
}
