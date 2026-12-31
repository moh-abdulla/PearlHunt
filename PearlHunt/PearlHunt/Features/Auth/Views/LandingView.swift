import SwiftUI

/// Prototype: Landing_Hadi_202402220
///
/// Follows the iOS Human Interface Guidelines:
/// - The logo and tagline sit in the middle; the actions sit at the bottom, within easy reach of the thumb.
/// - "Continue with Apple" uses Apple's own button, at the same size as the other buttons and listed first.
/// - One main action (Log in) and one secondary action (Sign up).
/// - Dynamic Type text styles; the screen scrolls if the text is made very large.
/// - Terms of Use and Privacy Policy open inside the app.
struct LandingView: View {
    @Binding var path: [AuthRoute]
    @State private var legalSheet: LegalSheet?
    @State private var appleError: String?

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: PHSpacing.s) {
                    PearlMark(size: 96)
                        .accessibilityHidden(true)
                    PearlWordmark(size: 34)
                        .accessibilityAddTraits(.isHeader)
                    Text("Discover, book and record hobbies and experiences in Bahrain.")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, PHSpacing.l)
                    HStack(spacing: PHSpacing.xs) {
                        ForEach(["Pottery", "Kayaking", "Cooking", "Crafts"], id: \.self) { tag in
                            Text(tag)
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.phSand, in: Capsule())
                        }
                    }
                    .padding(.top, PHSpacing.xs)
                    .accessibilityHidden(true)
                }
                .padding(PHSpacing.l)
                // Centred in the space above the buttons; scrolls only if it doesn't fit.
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .phScreenBackground()
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: PHSpacing.s) {
                if let appleError {
                    Label(appleError, systemImage: "exclamationmark.triangle")
                        .font(.phCaption)
                        .foregroundStyle(Color.phBrand)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                AppleSignInButton { message in
                    appleError = message
                    AccessibilityNotification.Announcement(message).post()
                }
                OrDivider()
                PHButton("Log in") { path.append(.logIn) }
                PHButton("Sign up", kind: .secondary) { path.append(.signUp) }
                TermsAgreementText(prefix: "By continuing you agree to the") { isTerms in
                    legalSheet = isTerms ? .terms : .privacy
                }
                .multilineTextAlignment(.center)
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.top, PHSpacing.s)
            .padding(.bottom, PHSpacing.xs)
            .background(Color.phBackground)
        }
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
