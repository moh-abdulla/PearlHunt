import Foundation
import FirebaseFirestore

/// A PearlHunt account. Stored in Firestore at `users/{uid}`.
/// Named `AppUser` so it doesn't clash with Firebase's own `User` type.
/// Only the fields every feature needs are here — add your own fields when your feature needs them.
/// New fields are optional, so older profiles still load.
nonisolated struct AppUser: Identifiable, Codable, Hashable {
    @DocumentID var id: String?          // the Firebase Auth uid
    var fullName: String
    var email: String
    var role: UserRole
    var bio: String?
    var photoURL: String?               // Cloudinary URL
    var createdAt: Date

    // F5 · Username (log in with it instead of the email). Also in `usernames/{username}`.
    var username: String? = nil

    // F5 · Profile setup / Edit profile
    var hobbies: [String]? = nil        // preferred hobby categories
    var acceptedTermsAt: Date? = nil    // when they agreed to the Terms of Use and Privacy Policy

    // F5 · Provider approval (providers only). nil = older account, treated as approved.
    var providerStatus: ProviderStatus? = nil
    var businessName: String? = nil
    var crNumber: String? = nil         // commercial registration number
    var documentURL: String? = nil      // proof of business (Cloudinary)
    var applicationSubmittedAt: Date? = nil
    var adminNote: String? = nil        // reason given by an admin (F9) when rejecting

    var initials: String {
        let parts = fullName.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first }.map { String($0) }.joined().uppercased()
    }

    /// Providers waiting for (or refused) admin approval can't use the provider tabs yet.
    var needsProviderApproval: Bool {
        role == .provider && (providerStatus == .pending || providerStatus == .rejected)
    }
}

/// Where a provider's application is. Admins (F9 · Ali Mohsin) change it to approved / rejected.
nonisolated enum ProviderStatus: String, Codable, Hashable {
    case pending
    case approved
    case rejected
}

/// The hobby categories people can pick in Profile setup and Edit profile.
nonisolated enum HobbyCategories {
    static let all = ["Pottery", "Kayaking", "Cooking", "Crafts", "Painting", "Diving", "Calligraphy",
                      "Photography", "Hiking", "Baking"]
}
