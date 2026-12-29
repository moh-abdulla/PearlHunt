import Foundation

/// One chat. Stored in Firestore at `conversations/{id}`.
/// Its messages live in the sub-collection `conversations/{id}/messages`.
///
/// Kinds:
/// - direct:   1-to-1 between two people
/// - group:    a group someone created
/// - provider: an Explorer asking a Provider about one activity (no friendship needed)
/// - event:    the group chat of a community event, run by its host
nonisolated struct Conversation: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case direct
        case group
        case provider
        case event
    }

    /// The Firestore document id. Not stored inside the document itself.
    var id: String = ""

    var kind: Kind
    var name: String?                    // groups only
    var memberIds: [String]
    var memberNames: [String: String]    // uid → full name (so the list doesn't need extra reads)
    var createdBy: String                // for event chats: the host
    var createdAt: Date

    var lastMessageText: String?
    var lastMessageSenderId: String?
    var lastMessageAt: Date

    var unread: [String: Int]            // uid → number of unread messages
    var mutedBy: [String]                // uids who muted this chat

    // Optional extras (older chats simply don't have them)
    var activity: ChatActivity? = nil        // provider chats
    var event: ChatEventInfo? = nil          // event chats
    var announcement: ChatAnnouncement? = nil // event chats: the host's pinned message

    enum CodingKeys: String, CodingKey {
        case kind, name, memberIds, memberNames, createdBy, createdAt
        case lastMessageText, lastMessageSenderId, lastMessageAt
        case unread, mutedBy
        case activity, event, announcement
    }
}

nonisolated extension Conversation {
    /// Chats with many people (groups and event chats): sender names, member list, Group info.
    var isGroup: Bool { kind == .group || kind == .event }
    var isEvent: Bool { kind == .event }
    var isProviderChat: Bool { kind == .provider }

    /// A 1-to-1 chat between the same two people always gets the same id,
    /// so opening "New message" with someone twice never makes a duplicate chat.
    static func directId(_ a: String, _ b: String) -> String {
        [a, b].sorted().joined(separator: "_")
    }

    /// One provider chat per Explorer per activity.
    static func providerChatId(activityId: String, explorerId: String) -> String {
        "activity_\(activityId)_\(explorerId)"
    }

    /// One group chat per event.
    static func eventChatId(eventId: String) -> String {
        "event_\(eventId)"
    }

    func otherMemberId(me: String) -> String? {
        memberIds.first { $0 != me }
    }

    /// "Saar Potters" for a group, the event title for an event chat,
    /// the other person's name for 1-to-1 and provider chats.
    func title(me: String) -> String {
        switch kind {
        case .group:
            return name ?? "Group"
        case .event:
            return event?.title ?? name ?? "Event chat"
        case .direct, .provider:
            guard let other = otherMemberId(me: me) else { return "Chat" }
            return memberNames[other] ?? "PearlHunt user"
        }
    }

    /// Small tag next to the name in the messages list.
    var tag: String? {
        switch kind {
        case .group: "Group"
        case .event: "Event"
        case .provider: "Activity"
        case .direct: nil
        }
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
            switch kind {
            case .group: return "Group created"
            case .event: return "Event chat created"
            case .provider: return "About \(activity?.title ?? "an activity")"
            case .direct: return "Say hi 👋"
            }
        }
        if lastMessageSenderId == me { return "You: \(text)" }
        if isGroup, let sender = lastMessageSenderId, let name = memberNames[sender] {
            let first = name.split(separator: " ").first.map(String.init) ?? name
            return "\(first): \(text)"
        }
        return text
    }
}
