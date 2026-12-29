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
        try await collection.document(uid).setData(data, merge: true)
    }

    func updateProfile(uid: String, fullName: String, bio: String) async throws {
        try await collection.document(uid).updateData([
            "fullName": fullName,
            "bio": bio
        ])
    }

    /// F5 · Edit profile / Profile setup: name, bio, hobbies and (optionally) a new photo URL.
    func updateProfile(uid: String, fullName: String, bio: String, hobbies: [String], photoURL: String?) async throws {
        var data: [String: Any] = [
            "fullName": fullName,
            "bio": bio,
            "hobbies": hobbies
        ]
        if let photoURL { data["photoURL"] = photoURL }
        try await collection.document(uid).updateData(data)
    }

    /// F5 · Provider approval: sends (or re-sends) the business details for an admin to check.
    func submitProviderApplication(uid: String, businessName: String, crNumber: String, documentURL: String?) async throws {
        var data: [String: Any] = [
            "providerStatus": ProviderStatus.pending.rawValue,
            "businessName": businessName,
            "crNumber": crNumber,
            "applicationSubmittedAt": Timestamp(date: .now),
            "adminNote": FieldValue.delete()
        ]
        if let documentURL { data["documentURL"] = documentURL }
        try await collection.document(uid).updateData(data)
    }

    func deleteUserData(uid: String) async throws {
        try await collection.document(uid).delete()
    }

    // MARK: - F5 · Saved settings (users/{uid}.preferences)

    /// Reads one group of settings, e.g. "notifications" or "privacy".
    func preferences(uid: String, group: String) async -> [String: Any] {
        let data = try? await collection.document(uid).getDocument().data()
        let preferences = data?["preferences"] as? [String: Any]
        return preferences?[group] as? [String: Any] ?? [:]
    }

    /// Saves one setting, e.g. group "notifications", key "bookings", value true.
    func setPreference(uid: String, group: String, key: String, value: Any) async throws {
        try await collection.document(uid).setData(
            ["preferences": [group: [key: value]]], merge: true)
    }

    // MARK: - F5 · Download my data

    /// Asks for a copy of the user's data (`dataRequests`). The file is prepared and emailed later.
    func requestDataDownload(uid: String, email: String, sections: [String], format: String) async throws {
        try await Firestore.firestore().collection("dataRequests").addDocument(data: [
            "uid": uid,
            "email": email,
            "sections": sections,
            "format": format,
            "status": "pending",
            "requestedAt": Timestamp(date: .now)
        ])
    }
}
