import SwiftUI

/// Prototype: SignUp_Hadi_202402220 + SignUpErrors_Hadi_202402220 + TermsModal_Hadi_202402220
struct SignUpView: View {
    @Binding var path: [AuthRoute]
    @Bindable var draft: SignUpDraft

    @State private var triedToContinue = false
    @State private var isCheckingUsername = false
    @State private var legalSheet: LegalSheet?
    @State private var availability = UsernameAvailability()

    private var nameError: String? {
        triedToContinue && draft.trimmedName.isEmpty ? "Please enter your full name." : nil
    }
    private var usernameError: String? {
        if let taken = draft.usernameTakenError { return taken }
        // (the live "already taken" message shows below the field instead)
        guard triedToContinue || !draft.username.isEmpty else { return nil }
        let name = draft.normalizedUsername
        if name.isEmpty { return triedToContinue ? "Please choose a username." : nil }
        return UsernameService.isValid(name) ? nil : UsernameService.rule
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
            && UsernameService.isValid(draft.normalizedUsername) && draft.usernameTakenError == nil
            && availability.state != .taken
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
                    PHTextField("Username", text: $draft.username, systemImage: "at", prompt: "e.g. sara_ahmed",
                                contentType: .username, error: usernameError)
                        .onChange(of: draft.username) { _, newValue in
                            draft.usernameTakenError = nil
                            let cleaned = UsernameService.filtered(newValue)
                            if cleaned != newValue { draft.username = cleaned }
                            availability.check(cleaned)
                        }
                    if usernameError == nil {
                        if availability.state == .idle {
                            Text("You can log in with your username or your email.")
                                .font(.phCaption)
                                .foregroundStyle(Color.phInk2)
                        } else {
                            UsernameAvailabilityLabel(state: availability.state, name: draft.normalizedUsername)
                        }
                    }
                }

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
                PHButton("Create account", isLoading: isCheckingUsername) {
                    triedToContinue = true
                    guard isValid else { return }
                    Task { await checkUsernameThenContinue() }
                }
                .disabled(isCheckingUsername)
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
        .onAppear { if draft.usernameTakenError == nil { availability.check(draft.username) } }
        .navigationTitle("Create account")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $legalSheet) { sheet in
            LegalView(isTerms: sheet == .terms)
        }
    }

    /// Makes sure nobody has the username before moving on.
    private func checkUsernameThenContinue() async {
        isCheckingUsername = true
        defer { isCheckingUsername = false }
        // If the check itself fails (e.g. no internet), carry on — it's checked again when the account is created.
        let available = (try? await UsernameService().isAvailable(draft.normalizedUsername)) ?? true
        if available {
            path.append(.accountType)
        } else {
            draft.usernameTakenError = "That username is already taken. Try another one."
            availability.markTaken(draft.normalizedUsername)
        }
    }
}
