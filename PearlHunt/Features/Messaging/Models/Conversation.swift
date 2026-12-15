import Foundation

/// One chat — either 1-to-1 ("direct") or a group.
/// Stored in Firestore at `conversations/{id}`.
/// Its messages live in the sub-collection `conversations/{id}/messages`.
nonisolated struct Conversation: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case direct
        case group
    }

    /// The Firestore document id. Not stored inside the document itself.
    var id: String = ""

    var kind: Kind
    var name: String?                    // groups only
    var memberIds: [String]
    var memberNames: [String: String]    // uid → full name (so the list doesn't need extra reads)
    var createdBy: String
    var createdAt: Date

    var lastMessageText: String?
    var lastMessageSenderId: String?
    var lastMessageAt: Date

    var unread: [String: Int]            // uid → number of unread messages
    var mutedBy: [String]                // uids who muted this chat

    enum CodingKeys: String, CodingKey {
        case kind, name, memberIds, memberNames, createdBy, createdAt
        case lastMessageText, lastMessageSenderId, lastMessageAt
        case unread, mutedBy
    }
}

nonisolated extension Conversation {
    var isGroup: Bool { kind == .group }

    /// A 1-to-1 chat between the same two people always gets the same id,
    /// so opening "New message" with someone twice never makes a duplicate chat.
    static func directId(_ a: String, _ b: String) -> String {
        [a, b].sorted().joined(separator: "_")
    }

    func otherMemberId(me: String) -> String? {
        memberIds.first { $0 != me }
    }

    /// "Saar Potters" for a group, the other person's name for a 1-to-1 chat.
    func title(me: String) -> String {
        if isGroup { return name ?? "Group" }
        guard let other = otherMemberId(me: me) else { return "Chat" }
        return memberNames[other] ?? "PearlHunt user"
    }

    /// Used to pick a stable avatar colour.
    func avatarSeed(me: String) -> String {
        isGroup ? id : (otherMemberId(me: me) ?? id)
    }

    func unreadCount(for uid: String) -> Int { unread[uid] ?? 0 }

    func isMuted(for uid: String) -> Bool { mutedBy.contains(uid) }

    /// The grey line under the name in the messages list, e.g. "Layla: See you at 4!".
    func preview(me: String) -> String {
        guard let text = lastMessageText else {
            return isGroup ? "Group created" : "Say hi 👋"
        }
        if lastMessageSenderId == me { return "You: \(text)" }
        if isGroup, let sender = lastMessageSenderId, let name = memberNames[sender] {
            let first = name.split(separator: " ").first.map(String.init) ?? name
            return "\(first): \(text)"
        }
        return text
    }
}
