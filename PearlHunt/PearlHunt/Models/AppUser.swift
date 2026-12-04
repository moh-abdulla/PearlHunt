import Foundation
import FirebaseFirestore

struct AppUser: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var fullName: String
    var email: String
    var role: UserRole
    var photoURL: String?
    var createdAt: Date

    var initials: String {
        let parts = fullName.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first }.map { String($0) }.joined().uppercased()
    }
}
