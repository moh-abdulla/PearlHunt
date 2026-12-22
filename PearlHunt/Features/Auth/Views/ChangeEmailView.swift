import SwiftUI
import FirebaseAuth

/// Prototype: EditEmail_Hadi_202402220 → VerifyNewEmail_Hadi_202402220
/// Firebase sends a link to the NEW address; the email only changes once that link is opened.
/// (`updateEmail` is blocked on Firebase projects with email enumeration protection, so we use
/// `sendEmailVerification(beforeUpdatingEmail:)` instead.)
struct ChangeEmailView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var newEmail = ""
    @State private var currentPassword = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var sentTo: String?

    private var currentEmail: String { Auth.auth().currentUser?.email ?? "" }
    private var trimmedEmail: String { newEmail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    private var emailError: String? {
        guard !trimmedEmail.isEmpty else { return nil }
        if !trimmedEmail.contains("@") || !trimmedEmail.contains(".") { return "Enter a valid email address." }
        if trimmedEmail == currentEmail.lowercased() { return "That's already your email." }
        return nil
    }
    private var canSend: Bool { !trimmedEmail.isEmpty && emailError == nil && !currentPassword.isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PHSpacing.m) {
                    PHTextField("Current email", text: .constant(currentEmail), systemImage: "envelope")
                        .disabled(true)
                    PHTextField("New email", text: $newEmail, systemImage: "envelope", prompt: "you@email.com",
                                keyboard: .emailAddress, contentType: .emailAddress, error: emailError)
                    PHTextField("Password", text: $currentPassword, systemImage: "lock", prompt: "Needed to confirm it's you",
                                isSecure: true, contentType: .password)
                    if let errorMessage {
                        MessageBanner(text: errorMessage, style: .error)
                    }
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .safeAreaInset(edge: .bottom) {
                PHButton("Send verification link", isLoading: isLoading) {
                    Task { await sendLink() }
                }
                .disabled(!canSend || isLoading)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.xs)
            }
            .navigationTitle("Change email")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .navigationDestination(item: $sentTo) { email in
                VerifyNewEmailView(email: email) { dismiss() }
            }
        }
    }

    private func sendLink() async {
        guard let user = Auth.auth().currentUser, let email = user.email else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let credential = EmailAuthProvider.credential(withEmail: email, password: currentPassword)
            try await user.reauthenticate(with: credential)
            try await user.sendEmailVerification(beforeUpdatingEmail: trimmedEmail)
            sentTo = trimmedEmail
        } catch {
            errorMessage = error.friendlyMessage
        }
    }
}

/// Prototype: VerifyNewEmail_Hadi_202402220
struct VerifyNewEmailView: View {
    let email: String
    let onDone: () -> Void

    @State private var isResending = false
    @State private var resentMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            Image(systemName: "envelope.badge")
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(Color.phTeal)
                .frame(width: 60, height: 60)
                .background(Color.phTealTint, in: Circle())
            Text("Verify your new email")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
            Text("We sent a link to **\(email)**. Open it to confirm — your email changes once it's verified. Until then, keep using your current email to log in.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
            if let resentMessage {
                MessageBanner(text: resentMessage, style: .success)
            }
            Spacer()
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.xs) {
                PHButton("Done") { onDone() }
                PHButton("Didn't get it? Resend", kind: .ghost, isLoading: isResending) {
                    Task { await resend() }
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.xs)
        }
        .navigationBarBackButtonHidden()
    }

    private func resend() async {
        guard let user = Auth.auth().currentUser else { return }
        isResending = true
        defer { isResending = false }
        do {
            try await user.sendEmailVerification(beforeUpdatingEmail: email)
            resentMessage = "Sent again. Check your inbox and spam folder."
        } catch {
            resentMessage = nil
        }
    }
}
