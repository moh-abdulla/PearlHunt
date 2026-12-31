import Foundation
import FirebaseFirestore

/// F5 · Usernames — Hadi Abbas
/// Lets people log in with their username instead of their email.
///
/// Firestore: `usernames/{username}` → { uid, email }
/// One document per username, so two people can't take the same one.
/// Usernames are lowercase, so "Hadi" and "hadi" count as the same username.
/// The username is also saved on the profile (`users/{uid}.username`).
nonisolated struct UsernameService {
    private var usernames: CollectionReference { Firestore.firestore().collection("usernames") }
    private var users: CollectionReference { Firestore.firestore().collection("users") }

    static let rule = "3–20 characters: letters, numbers, dots or underscores."

    /// Lowercase, no spaces, no leading "@".
    static func normalize(_ text: String) -> String {
        var name = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if name.hasPrefix("@") { name.removeFirst() }
        return name
    }

    /// Keeps only the characters a username may have (used while typing).
    static func filtered(_ text: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789._")
        return String(text.lowercased().filter { allowed.contains($0) }.prefix(20))
    }

    static func isValid(_ username: String) -> Bool {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789._")
        return (3...20).contains(username.count)
            && username.allSatisfy { allowed.contains($0) }
            && !username.hasPrefix(".") && !username.hasSuffix(".")
    }

    /// True if nobody has this username (or `uid` already owns it).
    func isAvailable(_ username: String, for uid: String? = nil) async throws -> Bool {
        let snapshot = try await usernames.document(username).getDocument()
        guard snapshot.exists else { return true }
        guard let uid else { return false }
        return (snapshot.data()?["uid"] as? String) == uid
    }

    /// The email that belongs to a username (for logging in), or nil if there's no such username.
    func email(for username: String) async throws -> String? {
        let snapshot = try await usernames.document(username).getDocument()
        return snapshot.data()?["email"] as? String
    }

    /// Gives `username` to this account and frees the old one (if they're changing it).
    func claim(_ username: String, uid: String, email: String, replacing oldUsername: String? = nil) async throws {
        guard try await isAvailable(username, for: uid) else { throw UsernameError.taken }
        let batch = Firestore.firestore().batch()
        batch.setData(["uid": uid, "email": email], forDocument: usernames.document(username))
        batch.setData(["username": username], forDocument: users.document(uid), merge: true)
        if let oldUsername, !oldUsername.isEmpty, oldUsername != username {
            batch.deleteDocument(usernames.document(oldUsername))
        }
        do {
            try await batch.commit()
        } catch let error as NSError where error.domain == FirestoreErrorDomain
                    && error.code == FirestoreErrorCode.permissionDenied.rawValue {
            // The rules only let you create a username nobody has. If two people pick the same one
            // at the same moment, the second one is refused here.
            throw UsernameError.taken
        }
    }

    /// Frees this account's username (when the account is deleted), so someone else can use it.
    func release(_ username: String?, uid: String) async {
        guard let username, !username.isEmpty else { return }
        let document = usernames.document(username)
        guard let snapshot = try? await document.getDocument(),
              (snapshot.data()?["uid"] as? String) == uid else { return }
        try? await document.delete()
    }

    /// Removes the username from a profile (used if it couldn't be reserved at sign-up).
    func clearUsername(uid: String) async throws {
        try await users.document(uid).updateData(["username": FieldValue.delete()])
    }
}

enum UsernameError: LocalizedError {
    case taken
    var errorDescription: String? { "That username is already taken." }
}
