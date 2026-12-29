import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

@MainActor
func f8LoadFriendships(
    _ uid: String
) async throws -> [F8Friendship] {

    let snapshot = try await Firestore.firestore()
        .collection(FirestoreCollections.friendships)
        .whereField("memberIDs", arrayContains: uid)
        .getDocuments()

    return try snapshot.documents.map {
        try $0.data(as: F8Friendship.self)
    }
    .sorted { $0.createdAt > $1.createdAt }
}


@MainActor
enum F8FriendsService {
    private static var collection: CollectionReference {
        Firestore.firestore().collection(FirestoreCollections.friendships)
    }

    static func search(name: String, excluding uid: String) async throws -> [F8FriendPerson] {
        let snapshot = try await Firestore.firestore()
            .collection(FirestoreCollections.users)
            .order(by: "fullName")
            .start(at: [name])
            .end(at: [name + "\u{f8ff}"])
            .limit(to: 25)
            .getDocuments()

        return snapshot.documents.compactMap { document in
            guard let user = try? document.data(as: AppUser.self),
                  user.role == .explorer,
                  let id = user.id,
                  id != uid else { return nil }

            return F8FriendPerson(id: id, name: user.fullName)
        }
    }

    static func read(_ id: String) async throws -> DocumentSnapshot {
        try await collection.document(id).getDocument()
    }

    static func save(_ value: F8Friendship) async throws {
        try await collection.document(value.id)
            .setData(Firestore.Encoder().encode(value))
    }

    static func update(_ id: String, fields: [String: Any]) async throws {
        try await collection.document(id).updateData(fields)
    }

    static func delete(_ id: String) async throws {
        try await collection.document(id).delete()
    }
}
