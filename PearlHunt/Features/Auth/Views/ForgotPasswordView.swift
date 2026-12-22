import SwiftUI

/// Prototype: ForgotPassword_Hadi_202402220
struct ForgotPasswordView: View {
    @Binding var path: [AuthRoute]
    @State var email: String

    @State private var errorMessage: String?
    @State private var isLoading = false
    private let authService = AuthService()

    init(path: Binding<[AuthRoute]>, email: String) {
        _path = path
        _email = State(initialValue: email)
    }

    private var trimmed: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isValid: Bool { trimmed.contains("@") && trimmed.contains(".") }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Image(systemName: "lock")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(Color.phBrand)
                    .frame(width: 60, height: 60)
                    .background(Color.phBrandTint, in: Circle())
                Text("Forgot your password?").font(.phTitle1).foregroundStyle(Color.phInk)
                Text("Enter the email you signed up with. We'll send you a link to set a new password.")
                    .font(.phSubhead).foregroundStyle(Color.phInk2)
                PHTextField("Email", text: $email, systemImage: "envelope", prompt: "you@email.com",
                            keyboard: .emailAddress, contentType: .emailAddress,
                            error: !trimmed.isEmpty && !isValid ? "Enter a valid email address." : nil)
                if let errorMessage {
                    MessageBanner(text: errorMessage, style: .error)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            PHButton("Send reset link", isLoading: isLoading) { Task { await send() } }
                .disabled(!isValid || isLoading)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.xs)
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private func send() async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }
        do {
            try await authService.resetPassword(email: trimmed)
            path.append(.resetLinkSent(trimmed))
        } catch {
            errorMessage = error.friendlyMessage
        }
    }
}

/// Prototype: ResetLinkSent_Hadi_202402220
struct ResetLinkSentView: View {
    @Binding var path: [AuthRoute]
    let email: String

    @State private var secondsLeft = 45
    @State private var isResending = false
    @State private var resentMessage: String?
    private let authService = AuthService()

    var body: some View {
        VStack(spacing: PHSpacing.s) {
            Spacer()
            Image(systemName: "envelope.open")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(Color.phTeal)
                .frame(width: 72, height: 72)
                .background(Color.phTealTint, in: Circle())
            Text("Check your inbox").font(.phTitle1).foregroundStyle(Color.phInk)
            Text("We sent a reset link to \(email). It expires in 30 minutes.")
                .font(.phSubhead).foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            if secondsLeft > 0 {
                Text("Didn't get it? Resend in 0:\(String(format: "%02d", secondsLeft))")
                    .font(.phFootnote).foregroundStyle(Color.phInk3)
            } else {
                Button(isResending ? "Sending…" : "Didn't get it? Resend") { Task { await resend() } }
                    .font(.phCallout)
                    .foregroundStyle(Color.phBrand)
                    .frame(minHeight: 44)
                    .disabled(isResending)
            }
            if let resentMessage {
                MessageBanner(text: resentMessage, style: .success)
            }
            Spacer()
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: .infinity)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.xs) {
                PHButton("Back to log in") { path = [.logIn] }
                PHButton("Use a different email", kind: .secondary) { path.removeLast() }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.xs)
        }
        .navigationBarBackButtonHidden()
        .task {
            while secondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                secondsLeft -= 1
            }
        }
    }

    private func resend() async {
        isResending = true
        defer { isResending = false }
        do {
            try await authService.resetPassword(email: email)
            resentMessage = "Sent again."
            secondsLeft = 45
            while secondsLeft > 0 {
                try? await Task.sleep(for: .seconds(1))
                secondsLeft -= 1
            }
        } catch {
            resentMessage = nil
        }
    }
}
