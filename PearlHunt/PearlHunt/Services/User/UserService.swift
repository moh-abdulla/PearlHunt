import Foundation
import FirebaseFirestore

/// Reads and writes user profiles in Firestore (`users/{uid}`).
struct UserService {
    private var collection: CollectionReference {
        Firestore.firestore().collection(FirestoreCollections.users)
    }

    /// Returns nil if the user has no profile document.
    func fetchUser(uid: String) async throws -> AppUser? {
        let snapshot = try await collection.document(uid).getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: AppUser.self)
    }

    func createUser(_ user: AppUser, uid: String) async throws {
        let data = try Firestore.Encoder().encode(user)
        try await collection.document(uid).setData(data)
    }
}
