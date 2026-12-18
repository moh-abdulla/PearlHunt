import Foundation
import FirebaseFirestore

struct UserService {
    private var collection: CollectionReference {
        Firestore.firestore().collection(FirestoreCollections.users)
    }

    func fetchUser(uid: String) async throws -> AppUser? {
        let snapshot = try await collection.document(uid).getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: AppUser.self)
    }

    func createUser(_ user: AppUser, uid: String) async throws {
        let data = try Firestore.Encoder().encode(user)
        try await collection.document(uid).setData(data)
    }
    
    func updateProfile(uid: String, fullName: String, bio: String) async throws {
        try await collection.document(uid).updateData([
            "fullName": fullName,
            "bio": bio
        ])
    }
    
    func deleteUserData(uid: String) async throws {
        try await collection.document(uid).delete()
    }
}
