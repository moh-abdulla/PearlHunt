import Foundation

/// One message inside a conversation.
/// Stored at `conversations/{conversationId}/messages/{id}`.
nonisolated struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case text
        case photo
        case activity   // an activity card shared with "Send to…"
    }

    /// A short copy of the message being replied to (shown as a quote in the bubble).
    struct ReplyPreview: Codable, Hashable, Sendable {
        var messageId: String
        var senderName: String
        var text: String            // "📷 Photo" for photos
    }

    var id: String = ""

    var senderId: String
    var senderName: String
    var kind: Kind
    var text: String
    var photoURL: String?
    var sentAt: Date
    var replyTo: ReplyPreview? = nil
    /// Set when the sender deleted the message (it stays as "This message was deleted").
    var deletedAt: Date? = nil
    /// Set when the sender edited the text (the bubble shows "Edited").
    var editedAt: Date? = nil
    var activity: ChatActivity? = nil

    /// True while the message is only on this phone and not yet saved on the server.
    /// Not stored in Firestore.
    var isPending: Bool = false

    enum CodingKeys: String, CodingKey {
        case senderId, senderName, kind, text, photoURL, sentAt, replyTo, activity, deletedAt, editedAt
    }

    /// Text used for previews, quotes and reports.
    var previewText: String {
        if isDeleted { return "Message deleted" }
        switch kind {
        case .text: return text
        case .photo: return "📷 Photo"
        case .activity: return "📍 \(activity?.title ?? "Activity")"
        }
    }

    var isDeleted: Bool { deletedAt != nil }
    var isEdited: Bool { editedAt != nil && !isDeleted }

    var senderFirstName: String {
        senderName.split(separator: " ").first.map(String.init) ?? senderName
    }
}

/// A person you can start a chat with (read from `users/{uid}`).
nonisolated struct ChatContact: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let photoURL: String?
}

/// The reasons on the "Report message" sheet.
nonisolated enum MessageReportReason: String, CaseIterable, Identifiable, Sendable {
    case spam = "Spam or scam"
    case harassment = "Harassment or hate"
    case inappropriate = "Inappropriate content"
    case other = "Something else"

    var id: String { rawValue }
}
