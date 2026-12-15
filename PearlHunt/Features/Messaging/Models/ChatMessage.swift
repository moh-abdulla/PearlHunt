import Foundation

/// One message inside a conversation.
/// Stored at `conversations/{conversationId}/messages/{id}`.
nonisolated struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case text
        case photo      // used in a later step (Cloudinary)
    }

    var id: String = ""

    var senderId: String
    var senderName: String
    var kind: Kind
    var text: String
    var photoURL: String?
    var sentAt: Date

    /// True while the message is only on this phone and not yet saved on the server.
    /// Not stored in Firestore.
    var isPending: Bool = false

    enum CodingKeys: String, CodingKey {
        case senderId, senderName, kind, text, photoURL, sentAt
    }
}

/// A person you can start a chat with (read from `users/{uid}`).
nonisolated struct ChatContact: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let photoURL: String?
}
