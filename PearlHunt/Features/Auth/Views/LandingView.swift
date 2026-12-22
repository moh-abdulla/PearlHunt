import SwiftUI

/// Prototype: Landing_Hadi_202402220
struct LandingView: View {
    @Binding var path: [AuthRoute]
    @State private var legalSheet: LegalSheet?

    var body: some View {
        ScrollView {
            VStack(spacing: PHSpacing.l) {
                Spacer(minLength: PHSpacing.xxl)
                VStack(spacing: PHSpacing.s) {
                    PearlMark(size: 96)
                    PearlWordmark(size: 34)
                    Text("Discover, book and record hobbies and experiences in Bahrain.")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, PHSpacing.l)
                    HStack(spacing: PHSpacing.xs) {
                        ForEach(["Pottery", "Kayaking", "Cooking", "Crafts"], id: \.self) { tag in
                            Text(tag)
                                .font(.phCaption)
                                .foregroundStyle(Color.phInk2)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.phSand, in: Capsule())
                        }
                    }
                    .accessibilityHidden(true)
                }
                Spacer(minLength: PHSpacing.xxl)

                VStack(spacing: PHSpacing.s) {
                    PHButton("Log in") { path.append(.logIn) }
                    PHButton("Sign up", kind: .secondary) { path.append(.signUp) }
                    TermsAgreementText(prefix: "By continuing you agree to the") { isTerms in
                        legalSheet = isTerms ? .terms : .privacy
                    }
                    .multilineTextAlignment(.center)
                }

                #if DEBUG
                // One-tap test accounts for every role (debug builds only, see App/DevTestLogin.swift).
                DevLoginPanel()
                #endif
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .toolbar(.hidden, for: .navigationBar)
        .sheet(item: $legalSheet) { sheet in
            LegalView(isTerms: sheet == .terms)
        }
    }
}

enum LegalSheet: String, Identifiable {
    case terms, privacy
    var id: String { rawValue }
}
