import SwiftUI

/// Prototype: SignUp_Hadi_202402220 + SignUpErrors_Hadi_202402220 + TermsModal_Hadi_202402220
struct SignUpView: View {
    @Binding var path: [AuthRoute]
    @Bindable var draft: SignUpDraft

    @State private var triedToContinue = false
    @State private var legalSheet: LegalSheet?

    private var nameError: String? {
        triedToContinue && draft.trimmedName.isEmpty ? "Please enter your full name." : nil
    }
    private var emailError: String? {
        if let taken = draft.emailTakenError { return taken }
        guard triedToContinue || !draft.email.isEmpty else { return nil }
        let email = draft.trimmedEmail
        if email.isEmpty { return triedToContinue ? "Please enter your email." : nil }
        return email.contains("@") && email.contains(".") ? nil : "Enter a valid email address."
    }
    private var passwordError: String? {
        guard triedToContinue || !draft.password.isEmpty else { return nil }
        return PasswordStrength.of(draft.password) == .weak ? PasswordStrength.rule : nil
    }
    private var termsError: Bool { triedToContinue && !draft.acceptedTerms }
    private var isValid: Bool {
        !draft.trimmedName.isEmpty && draft.emailTakenError == nil
            && draft.trimmedEmail.contains("@") && draft.trimmedEmail.contains(".")
            && PasswordStrength.of(draft.password) != .weak && draft.acceptedTerms
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text("Join PearlHunt to find hobbies near you and keep a record of everything you try.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)

                PHTextField("Full name", text: $draft.fullName, systemImage: "person", prompt: "e.g. Sara Ahmed",
                            contentType: .name, error: nameError)

                VStack(alignment: .leading, spacing: 4) {
                    PHTextField("Email", text: $draft.email, systemImage: "envelope", prompt: "you@email.com",
                                keyboard: .emailAddress, contentType: .emailAddress, error: emailError)
                        .onChange(of: draft.email) { draft.emailTakenError = nil }
                    if draft.emailTakenError != nil {
                        Button("Log in instead →") { path = [.logIn] }
                            .font(.phCallout)
                            .foregroundStyle(Color.phBrand)
                            .frame(minHeight: 44)
                    }
                }

                VStack(alignment: .leading, spacing: PHSpacing.xs) {
                    PHTextField("Password", text: $draft.password, systemImage: "lock", prompt: "8+ characters",
                                isSecure: true, contentType: .newPassword, error: passwordError)
                    if !draft.password.isEmpty {
                        PasswordStrengthMeter(password: draft.password)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    PHCheckbox(isOn: $draft.acceptedTerms, hasError: termsError) {
                        TermsAgreementText { isTerms in legalSheet = isTerms ? .terms : .privacy }
                    }
                    .frame(minHeight: 44)
                    if termsError {
                        Label("Please accept the Terms of Use and Privacy Policy to continue.",
                              systemImage: "exclamationmark.triangle")
                            .font(.phCaption)
                            .foregroundStyle(Color.phBrand)
                    }
                }
            }
            .padding(PHSpacing.l)
        }
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.xs) {
                PHButton("Create account") {
                    triedToContinue = true
                    if isValid { path.append(.accountType) }
                }
                HStack(spacing: 4) {
                    Text("Already have an account?").foregroundStyle(Color.phInk2)
                    Button("Log in") { path = [.logIn] }
                        .foregroundStyle(Color.phBrand)
                        .frame(minHeight: 44)
                }
                .font(.phCallout)
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.xs)
            .background(Color.phBackground)
        }
        .navigationTitle("Create account")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $legalSheet) { sheet in
            LegalView(isTerms: sheet == .terms)
        }
    }
}
