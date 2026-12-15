import Foundation
import FirebaseFirestore

/// A PearlHunt account. Stored in Firestore at `users/{uid}`.
/// Named `AppUser` so it doesn't clash with Firebase's own `User` type.
/// Only the fields every feature needs are here — add your own fields when your feature needs them.
nonisolated struct AppUser: Identifiable, Codable, Hashable {
    @DocumentID var id: String?          // the Firebase Auth uid
    var fullName: String
    var email: String
    var role: UserRole
    var bio: String?
    var photoURL: String?               // Cloudinary URL
    var createdAt: Date

    var initials: String {
        let parts = fullName.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first }.map { String($0) }.joined().uppercased()
    }
}
