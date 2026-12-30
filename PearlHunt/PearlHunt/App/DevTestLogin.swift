#if DEBUG
import Foundation

// DEBUG BUILDS ONLY — none of this exists in a Release / TestFlight build.
//
// Test accounts (one per role). Log in with them normally on the Log in screen:
//   test.explorer@pearlhunt.test   / PearlHuntTest123
//   test.provider@pearlhunt.test   / PearlHuntTest123
//   test.host@pearlhunt.test       / PearlHuntTest123
//   test.admin@pearlhunt.test      / PearlHuntTest123
// Their emails are made up, so they skip email verification and provider approval.

enum DevTestAccounts {
    static let domain = "pearlhunt.test"

    static func isTestEmail(_ email: String?) -> Bool {
        email?.hasSuffix("@\(domain)") ?? false
    }

    /// Demo accounts for the presentation (sara.explorer.demo@pearlhunt.dev, …) also have made-up
    /// emails, so they skip email verification too. Unlike test accounts they still go through
    /// provider approval, so the pending and rejected provider demos show those screens.
    static let demoDomain = "pearlhunt.dev"

    static func isDemoEmail(_ email: String?) -> Bool {
        email?.hasSuffix("@\(demoDomain)") ?? false
    }
}
#endif
