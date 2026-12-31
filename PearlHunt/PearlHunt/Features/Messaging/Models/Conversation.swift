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
    var mutedBy: [String]                // uids who muted this chat for good ("Always")
    /// uid → when their mute ends ("8 hours" / "1 week"). Older chats don't have it.
    var mutedUntil: [String: Date]? = nil

    // Optional extras (older chats simply don't have them)
    var activity: ChatActivity? = nil        // provider chats
    var event: ChatEventInfo? = nil          // event chats
    var announcement: ChatAnnouncement? = nil // event chats: the host's pinned message
    /// Any chat: a message pinned at the top (anyone in the chat can pin; event chats use `announcement`).
    var pinnedMessage: ChatAnnouncement? = nil
    /// uid → when they last opened the chat (for "Seen" / "Seen by 3" and message info).
    var readAt: [String: Date]? = nil

    // Chat list settings — each person's own (others never see them)
    /// uid → when they pinned the chat (pinned chats stay at the top, newest pin first).
    var pinnedAt: [String: Date]? = nil
    /// People who archived the chat (it moves into "Archived").
    var archivedBy: [String]? = nil
    /// People who tapped "Mark as unread" (shows a dot until they open it).
    var markedUnreadBy: [String]? = nil
    /// uid → when they deleted the chat from their list (it comes back with the next new message).
    var hiddenAt: [String: Date]? = nil

    // Groups
    /// Admins besides the creator (the creator — or an event's host — is always an admin).
    var adminIds: [String]? = nil
    /// Group photo (Cloudinary).
    var photoURL: String? = nil
    /// Who can do what (admins can change these). Missing = everyone can.
    var settings: GroupSettings? = nil

    enum CodingKeys: String, CodingKey {
        case kind, name, memberIds, memberNames, createdBy, createdAt
        case lastMessageText, lastMessageSenderId, lastMessageAt
        case unread, mutedBy, mutedUntil
        case activity, event, announcement, pinnedMessage, readAt
        case pinnedAt, archivedBy, markedUnreadBy, hiddenAt
        case adminIds, photoURL, settings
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

    // MARK: Group admins & permissions

    func isAdmin(_ uid: String) -> Bool {
        createdBy == uid || (adminIds?.contains(uid) ?? false)
    }

    /// Can this person do this in the group? Admins always can; others depend on the group settings.
    func can(_ uid: String, _ permission: GroupPermission) -> Bool {
        guard isGroup else { return true }
        if isAdmin(uid) { return true }
        // Event chats: only the host edits info or adds people (attendees join through the event).
        if isEvent, permission == .editInfo || permission == .addMembers { return false }
        let settings = settings ?? GroupSettings()
        switch permission {
        case .sendMessages: return !settings.onlyAdminsSend
        case .editInfo: return !settings.onlyAdminsEditInfo
        case .addMembers: return !settings.onlyAdminsAdd
        case .createPolls: return !settings.onlyAdminsPolls
        case .mentionEveryone: return !settings.onlyAdminsMentionEveryone
        }
    }

    func isPinned(for uid: String) -> Bool { pinnedAt?[uid] != nil }
    func isArchived(for uid: String) -> Bool { archivedBy?.contains(uid) ?? false }
    func isMarkedUnread(for uid: String) -> Bool { markedUnreadBy?.contains(uid) ?? false }

    /// Deleted from my list, and nothing new has arrived since.
    func isHidden(for uid: String) -> Bool {
        guard let hidden = hiddenAt?[uid] else { return false }
        return hidden >= lastMessageAt
    }

    /// Unread count or the "marked as unread" dot.
    func showsUnread(for uid: String) -> Bool {
        unreadCount(for: uid) > 0 || isMarkedUnread(for: uid)
    }

    /// The other members who have opened the chat since this message was sent.
    func readers(of message: ChatMessage, me: String) -> [String] {
        memberIds.filter { uid in
            uid != me && uid != message.senderId && (readAt?[uid].map { $0 >= message.sentAt } ?? false)
        }
    }

    /// Muted "Always", or a timed mute that hasn't ended yet.
    func isMuted(for uid: String) -> Bool {
        if mutedBy.contains(uid) { return true }
        if let end = mutedUntil?[uid] { return end > .now }
        return false
    }

    /// When a timed mute ends (nil if not muted, or muted "Always").
    func muteEnds(for uid: String) -> Date? {
        guard !mutedBy.contains(uid), let end = mutedUntil?[uid], end > .now else { return nil }
        return end
    }

    /// "Muted until 9:30 PM", "Muted until Tue, 6 Jan", or "Muted" for Always.
    func muteDescription(for uid: String) -> String? {
        guard isMuted(for: uid) else { return nil }
        guard let end = muteEnds(for: uid) else { return "Muted" }
        let time = Calendar.current.isDateInToday(end)
            ? end.formatted(date: .omitted, time: .shortened)
            : end.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
        return "Muted until \(time)"
    }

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

/// How long to mute a chat (like WhatsApp): 8 hours, 1 day, 1 week or Always.
nonisolated enum ChatMuteDuration: String, CaseIterable, Identifiable, Sendable {
    case eightHours = "8 hours"
    case oneDay = "1 day"
    case oneWeek = "1 week"
    case always = "Always"

    var id: String { rawValue }

    /// When the mute ends (nil = never).
    var endDate: Date? {
        switch self {
        case .eightHours: return Date.now.addingTimeInterval(8 * 60 * 60)
        case .oneDay: return Date.now.addingTimeInterval(24 * 60 * 60)
        case .oneWeek: return Date.now.addingTimeInterval(7 * 24 * 60 * 60)
        case .always: return nil
        }
    }
}

/// Group settings: each switch limits something to admins only.
nonisolated struct GroupSettings: Codable, Hashable, Sendable {
    var onlyAdminsSend = false
    var onlyAdminsEditInfo = false
    var onlyAdminsAdd = false
    var onlyAdminsPolls = false
    var onlyAdminsMentionEveryone = true     // @everyone is admins-only unless changed
}

nonisolated enum GroupPermission: Sendable {
    case sendMessages, editInfo, addMembers, createPolls, mentionEveryone
}
