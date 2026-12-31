import Foundation

/// One message inside a conversation.
/// Stored at `conversations/{conversationId}/messages/{id}`.
nonisolated struct ChatMessage: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case text
        case photo
        case activity   // an activity card shared with "Send to…"
        case poll       // a question with options people vote on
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
    /// uid → emoji (one reaction per person, like WhatsApp).
    var reactions: [String: String]? = nil
    /// People who starred (saved) this message — only they see the ⭐.
    var starredBy: [String]? = nil
    /// Shows "Forwarded" above the message.
    var forwarded: Bool? = nil
    /// Polls: the question and options. Votes are uid → chosen option numbers.
    var poll: ChatPoll? = nil
    var votes: [String: [Int]]? = nil
    /// People @mentioned in this message (they're notified even if the chat is muted).
    var mentions: [String]? = nil
    /// "@everyone" was used.
    var mentionsEveryone: Bool? = nil

    /// True while the message is only on this phone and not yet saved on the server.
    /// Not stored in Firestore.
    var isPending: Bool = false

    enum CodingKeys: String, CodingKey {
        case senderId, senderName, kind, text, photoURL, sentAt, replyTo, activity, deletedAt, editedAt
        case reactions, starredBy, forwarded, poll, votes, mentions, mentionsEveryone
    }

    /// Text used for previews, quotes and reports.
    var previewText: String {
        if isDeleted { return "Message deleted" }
        switch kind {
        case .text: return text
        case .photo: return "📷 Photo"
        case .activity: return "📍 \(activity?.title ?? "Activity")"
        case .poll: return "📊 \(poll?.question ?? "Poll")"
        }
    }

    // MARK: Polls

    /// How many people chose each option.
    func voteCount(for option: Int) -> Int {
        (votes ?? [:]).values.filter { $0.contains(option) }.count
    }

    /// How many people voted at all.
    var voterCount: Int { (votes ?? [:]).values.filter { !$0.isEmpty }.count }

    func myVotes(_ uid: String) -> [Int] { votes?[uid] ?? [] }

    func isMentioning(_ uid: String) -> Bool {
        mentionsEveryone == true || (mentions?.contains(uid) ?? false)
    }

    var isDeleted: Bool { deletedAt != nil }
    var isEdited: Bool { editedAt != nil && !isDeleted }

    var isForwarded: Bool { forwarded == true }

    func isStarred(by uid: String) -> Bool { starredBy?.contains(uid) ?? false }

    func reaction(of uid: String) -> String? { reactions?[uid] }

    /// Each emoji with how many people used it, most used first: [("❤️", 3), ("😂", 1)].
    var reactionCounts: [(emoji: String, count: Int)] {
        let counts = Dictionary(grouping: (reactions ?? [:]).values, by: { $0 }).mapValues(\.count)
        return counts.map { (emoji: $0.key, count: $0.value) }
            .sorted { $0.count != $1.count ? $0.count > $1.count : $0.emoji < $1.emoji }
    }

    static let quickReactions = ["❤️", "👍", "😂", "😮", "😢", "🙏"]

    var senderFirstName: String {
        senderName.split(separator: " ").first.map(String.init) ?? senderName
    }
}

/// A poll: a question and 2–6 options.
nonisolated struct ChatPoll: Codable, Hashable, Sendable {
    var question: String
    var options: [String]
    var allowsMultiple: Bool = false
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
