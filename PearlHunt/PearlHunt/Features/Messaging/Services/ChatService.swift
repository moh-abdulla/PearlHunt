import Foundation
import FirebaseFirestore

nonisolated enum ChatCollections {
    static let conversations = "conversations"
    static let messages = "messages"
    static let users = "users"
    static let reports = "reports"   // shared moderation queue (same as FirestoreCollections.reports in main)
}

/// Everything F6 reads from or writes to Firestore.
/// The `listen...` functions are real-time: Firestore calls `onChange` again
/// every time something changes on ANY phone, so all users see new messages instantly.
nonisolated struct ChatService {
    private var db: Firestore { Firestore.firestore() }
    private var conversations: CollectionReference { db.collection(ChatCollections.conversations) }

    private func messages(of conversationId: String) -> CollectionReference {
        conversations.document(conversationId).collection(ChatCollections.messages)
    }

    // MARK: - Listening (real-time)

    /// All chats the user is a member of, newest activity first.
    func listenToConversations(
        for uid: String,
        onChange: @escaping @Sendable ([Conversation]) -> Void
    ) -> ListenerRegistration {
        conversations
            .whereField("memberIds", arrayContains: uid)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("[Chat] conversations listener error:", error.localizedDescription)
                    return
                }
                let items: [Conversation] = snapshot?.documents.compactMap { doc in
                    guard var conversation = try? doc.data(as: Conversation.self) else { return nil }
                    conversation.id = doc.documentID
                    return conversation
                } ?? []
                // Sorted here instead of in the query, so Firestore doesn't need a composite index.
                onChange(items.sorted { $0.lastMessageAt > $1.lastMessageAt })
            }
    }

    /// A single chat (to keep its name, members and unread counts fresh while it's open).
    func listenToConversation(
        id: String,
        onChange: @escaping @Sendable (Conversation) -> Void
    ) -> ListenerRegistration {
        conversations.document(id).addSnapshotListener { snapshot, error in
            if let error {
                print("[Chat] conversation listener error:", error.localizedDescription)
                return
            }
            guard let snapshot, snapshot.exists,
                  var conversation = try? snapshot.data(as: Conversation.self) else { return }
            conversation.id = snapshot.documentID
            onChange(conversation)
        }
    }

    /// The latest messages of a chat, oldest first.
    func listenToMessages(
        in conversationId: String,
        onChange: @escaping @Sendable ([ChatMessage]) -> Void
    ) -> ListenerRegistration {
        messages(of: conversationId)
            .order(by: "sentAt")
            .limit(toLast: 300)
            // Metadata changes tell us when a message goes from "Sending…" to "Sent".
            .addSnapshotListener(includeMetadataChanges: true) { snapshot, error in
                if let error {
                    print("[Chat] messages listener error:", error.localizedDescription)
                    return
                }
                let items: [ChatMessage] = snapshot?.documents.compactMap { doc in
                    guard var message = try? doc.data(as: ChatMessage.self) else { return nil }
                    message.id = doc.documentID
                    message.isPending = doc.metadata.hasPendingWrites
                    return message
                } ?? []
                onChange(items)
            }
    }

    // MARK: - People

    /// Everyone in `users` except me.
    /// TODO: when F8 (friends) is ready, swap this for the user's friends list.
    func fetchContacts(excluding uid: String) async throws -> [ChatContact] {
        let snapshot = try await db.collection(ChatCollections.users).getDocuments()
        return snapshot.documents
            .filter { $0.documentID != uid }
            .map { doc in
                let data = doc.data()
                let name = (data["fullName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "PearlHunt user"
                return ChatContact(id: doc.documentID, name: name, photoURL: data["photoURL"] as? String)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    // MARK: - Creating chats

    /// Opens the existing 1-to-1 chat with `other`, or creates it.
    func openDirectChat(myId: String, myName: String, with other: ChatContact) async throws -> Conversation {
        let id = Conversation.directId(myId, other.id)
        let ref = conversations.document(id)

        let snapshot = try await ref.getDocument()
        if snapshot.exists, var existing = try? snapshot.data(as: Conversation.self) {
            existing.id = id
            return existing
        }

        let now = Date()
        var conversation = Conversation(
            kind: .direct,
            name: nil,
            memberIds: [myId, other.id],
            memberNames: [myId: myName, other.id: other.name],
            createdBy: myId,
            createdAt: now,
            lastMessageText: nil,
            lastMessageSenderId: nil,
            lastMessageAt: now,
            unread: [myId: 0, other.id: 0],
            mutedBy: []
        )
        try ref.setData(from: conversation)
        conversation.id = id
        return conversation
    }

    func createGroup(name: String, myId: String, myName: String, members: [ChatContact]) throws -> Conversation {
        let ref = conversations.document()
        var names = [myId: myName]
        var unread = [myId: 0]
        for member in members {
            names[member.id] = member.name
            unread[member.id] = 0
        }

        let now = Date()
        var conversation = Conversation(
            kind: .group,
            name: name,
            memberIds: [myId] + members.map(\.id),
            memberNames: names,
            createdBy: myId,
            createdAt: now,
            lastMessageText: nil,
            lastMessageSenderId: nil,
            lastMessageAt: now,
            unread: unread,
            mutedBy: []
        )
        try ref.setData(from: conversation)
        conversation.id = ref.documentID
        // F5 notifications inbox: tell everyone they were added.
        let memberIds = members.map(\.id)
        Task {
            for uid in memberIds {
                try? await NotificationService().send(to: uid, kind: .group,
                                                      title: "\(myName) added you to \(name)",
                                                      body: "Say hi in the group chat.")
            }
        }
        return conversation
    }

    // MARK: - Provider & event chats

    /// Prototype: ProviderChat. An Explorer asks a Provider about one activity.
    /// No friendship needed. Opens the existing chat if there already is one.
    func openProviderChat(activity: ChatActivity, explorerId: String, explorerName: String) async throws -> Conversation {
        let id = Conversation.providerChatId(activityId: activity.id, explorerId: explorerId)
        let ref = conversations.document(id)

        let snapshot = try await ref.getDocument()
        if snapshot.exists, var existing = try? snapshot.data(as: Conversation.self) {
            existing.id = id
            return existing
        }

        let now = Date()
        var conversation = Conversation(
            kind: .provider,
            name: nil,
            memberIds: [explorerId, activity.providerId],
            memberNames: [explorerId: explorerName, activity.providerId: activity.providerName],
            createdBy: explorerId,
            createdAt: now,
            lastMessageText: nil,
            lastMessageSenderId: nil,
            lastMessageAt: now,
            unread: [explorerId: 0, activity.providerId: 0],
            mutedBy: [],
            activity: activity
        )
        try ref.setData(from: conversation)
        conversation.id = id
        return conversation
    }

    /// Prototype: EventChat. Made by the host when the event is created (F10 calls this).
    /// `attendees` is optional — people can also join later with `joinEventChat`.
    func createEventChat(event: ChatEventInfo, hostId: String, hostName: String,
                         attendees: [ChatContact] = []) async throws -> Conversation {
        let id = Conversation.eventChatId(eventId: event.eventId)
        let ref = conversations.document(id)

        let snapshot = try await ref.getDocument()
        if snapshot.exists, var existing = try? snapshot.data(as: Conversation.self) {
            existing.id = id
            if !attendees.isEmpty { try await addMembers(attendees, to: id) }
            return existing
        }

        var names = [hostId: hostName]
        var unread = [hostId: 0]
        for person in attendees {
            names[person.id] = person.name
            unread[person.id] = 0
        }
        let now = Date()
        var conversation = Conversation(
            kind: .event,
            name: event.title,
            memberIds: [hostId] + attendees.map(\.id),
            memberNames: names,
            createdBy: hostId,
            createdAt: now,
            lastMessageText: nil,
            lastMessageSenderId: nil,
            lastMessageAt: now,
            unread: unread,
            mutedBy: [],
            event: event
        )
        try ref.setData(from: conversation)
        conversation.id = id
        return conversation
    }

    /// An Explorer joins an event's chat (F10/F4 call this when they sign up for the event).
    func joinEventChat(eventId: String, uid: String, name: String) async throws {
        try await conversations.document(Conversation.eventChatId(eventId: eventId)).updateData([
            "memberIds": FieldValue.arrayUnion([uid]),
            "memberNames.\(uid)": name,
            "unread.\(uid)": 0
        ])
    }

    /// Host pins a message at the top of the event chat ("Announcement from host · pinned").
    func pinAnnouncement(_ message: ChatMessage, in conversationId: String) async throws {
        let announcement = ChatAnnouncement(messageId: message.id, text: message.previewText,
                                            senderName: message.senderName, pinnedAt: .now)
        let encoded = try Firestore.Encoder().encode(announcement)
        try await conversations.document(conversationId).updateData(["announcement": encoded])
    }

    func unpinAnnouncement(in conversationId: String) async throws {
        try await conversations.document(conversationId).updateData(["announcement": FieldValue.delete()])
    }

    // MARK: - Messages

    func sendText(_ text: String, in conversation: Conversation, senderId: String, senderName: String,
                  replyTo: ChatMessage.ReplyPreview? = nil) async throws {
        let message = ChatMessage(senderId: senderId, senderName: senderName, kind: .text,
                                  text: text, photoURL: nil, sentAt: .now, replyTo: replyTo)
        try await send(message, preview: text, in: conversation)
    }

    func sendPhoto(url: String, in conversation: Conversation, senderId: String, senderName: String,
                   replyTo: ChatMessage.ReplyPreview? = nil) async throws {
        let message = ChatMessage(senderId: senderId, senderName: senderName, kind: .photo,
                                  text: "", photoURL: url, sentAt: .now, replyTo: replyTo)
        try await send(message, preview: "📷 Photo", in: conversation)
    }

    /// "Send to…": shares an activity card into a chat.
    func sendActivity(_ activity: ChatActivity, in conversation: Conversation,
                      senderId: String, senderName: String) async throws {
        let message = ChatMessage(senderId: senderId, senderName: senderName, kind: .activity,
                                  text: "", photoURL: nil, sentAt: .now, activity: activity)
        try await send(message, preview: "📍 \(activity.title)", in: conversation)
    }

    /// Saves the message and updates the chat's preview + everyone else's unread count,
    /// all in one batch so they never get out of sync.
    private func send(_ message: ChatMessage, preview: String, in conversation: Conversation) async throws {
        let conversationRef = conversations.document(conversation.id)
        let messageRef = conversationRef.collection(ChatCollections.messages).document()

        var updates: [String: Any] = [
            "lastMessageText": preview,
            "lastMessageSenderId": message.senderId,
            "lastMessageAt": Timestamp(date: message.sentAt)
        ]
        for memberId in conversation.memberIds where memberId != message.senderId {
            updates["unread.\(memberId)"] = FieldValue.increment(Int64(1))
        }

        let batch = db.batch()
        try batch.setData(from: message, forDocument: messageRef)
        batch.updateData(updates, forDocument: conversationRef)
        try await batch.commit()
    }

    /// Deletes one of my messages for everyone. The message stays in place as
    /// "This message was deleted" (text, photo, card and quote are removed), so replies still make sense.
    /// If it was the chat's latest message, the preview in the messages list changes too,
    /// and if the host had pinned it, the announcement is removed.
    func deleteMessage(_ message: ChatMessage, in conversation: Conversation, isLatest: Bool) async throws {
        let conversationRef = conversations.document(conversation.id)
        let batch = db.batch()
        batch.updateData([
            "deletedAt": Timestamp(date: .now),
            "text": "",
            "photoURL": FieldValue.delete(),
            "activity": FieldValue.delete(),
            "replyTo": FieldValue.delete()
        ], forDocument: conversationRef.collection(ChatCollections.messages).document(message.id))

        var updates: [String: Any] = [:]
        if isLatest { updates["lastMessageText"] = "Message deleted" }
        if conversation.announcement?.messageId == message.id { updates["announcement"] = FieldValue.delete() }
        if !updates.isEmpty { batch.updateData(updates, forDocument: conversationRef) }

        try await batch.commit()
    }

    /// Edits the text of one of my own messages. Everyone in the chat sees the new text and "Edited".
    func editMessage(_ message: ChatMessage, newText: String, in conversation: Conversation, isLatest: Bool) async throws {
        let conversationRef = conversations.document(conversation.id)
        let batch = db.batch()
        batch.updateData([
            "text": newText,
            "editedAt": Timestamp(date: .now)
        ], forDocument: conversationRef.collection(ChatCollections.messages).document(message.id))
        // Keep the preview in the messages list up to date.
        if isLatest {
            batch.updateData(["lastMessageText": newText], forDocument: conversationRef)
        }
        try await batch.commit()
    }

    /// Clears my unread badge for this chat.
    func markRead(conversationId: String, uid: String) async throws {
        try await conversations.document(conversationId).updateData(["unread.\(uid)": 0])
    }

    // MARK: - Group settings

    /// Mutes a chat for 8 hours, 1 week or Always — or unmutes it (`nil`). Only affects this person.
    /// "Always" goes in `mutedBy`; timed mutes go in `mutedUntil.{uid}`.
    func setMute(_ duration: ChatMuteDuration?, conversationId: String, uid: String) async throws {
        var updates: [String: Any] = [:]
        switch duration {
        case .none:
            updates["mutedBy"] = FieldValue.arrayRemove([uid])
            updates["mutedUntil.\(uid)"] = FieldValue.delete()
        case .some(.always):
            updates["mutedBy"] = FieldValue.arrayUnion([uid])
            updates["mutedUntil.\(uid)"] = FieldValue.delete()
        case .some(let timed):
            updates["mutedBy"] = FieldValue.arrayRemove([uid])
            updates["mutedUntil.\(uid)"] = Timestamp(date: timed.endDate ?? .now)
        }
        try await conversations.document(conversationId).updateData(updates)
    }

    func renameGroup(conversationId: String, name: String) async throws {
        try await conversations.document(conversationId).updateData(["name": name])
    }

    func leaveGroup(conversationId: String, uid: String) async throws {
        try await conversations.document(conversationId).updateData([
            "memberIds": FieldValue.arrayRemove([uid]),
            "mutedBy": FieldValue.arrayRemove([uid]),
            "mutedUntil.\(uid)": FieldValue.delete(),
            "unread.\(uid)": FieldValue.delete()
        ])
    }

    /// Adds people to a group. Their unread count starts at 0.
    func addMembers(_ members: [ChatContact], to conversationId: String) async throws {
        guard !members.isEmpty else { return }
        var updates: [String: Any] = [
            "memberIds": FieldValue.arrayUnion(members.map(\.id))
        ]
        for member in members {
            updates["memberNames.\(member.id)"] = member.name
            updates["unread.\(member.id)"] = 0
        }
        try await conversations.document(conversationId).updateData(updates)
    }

    /// Removes someone from a group (the creator does this from Group info).
    /// Their name stays in `memberNames` so their old messages still show who sent them.
    func removeMember(_ uid: String, from conversationId: String) async throws {
        try await conversations.document(conversationId).updateData([
            "memberIds": FieldValue.arrayRemove([uid]),
            "mutedBy": FieldValue.arrayRemove([uid]),
            "mutedUntil.\(uid)": FieldValue.delete(),
            "unread.\(uid)": FieldValue.delete()
        ])
    }

    // MARK: - Reporting

    /// Reports a person (from their profile) to the same moderation queue as messages and listings.
    func reportUser(userId: String, userName: String, reason: MessageReportReason, details: String? = nil,
                    reporterId: String) async throws {
        try await db.collection(ChatCollections.reports).addDocument(data: [
            "targetType": "user",
            "targetId": userId,
            "reportedUserId": userId,
            "reportedUserName": userName,
            "reason": reason.rawValue,
            "details": details ?? "",
            "reporterId": reporterId,
            "status": "open",
            "createdAt": Timestamp(date: .now)
        ])
    }

    /// Sends a message report to the team's moderation queue (`reports`), the same collection
    /// F1 uses for listing reports, so F7 / F9 admins see both in one place.
    /// Admins get the reported message plus up to 5 messages around it.
    func reportMessage(
        _ message: ChatMessage,
        in conversationId: String,
        reason: MessageReportReason,
        details: String? = nil,
        reporterId: String,
        context: [ChatMessage]
    ) async throws {
        let contextData: [[String: Any]] = context.map { item in
            [
                "messageId": item.id,
                "senderId": item.senderId,
                "senderName": item.senderName,
                "text": item.previewText,
                "photoURL": item.photoURL ?? "",
                "sentAt": Timestamp(date: item.sentAt)
            ]
        }
        try await db.collection(ChatCollections.reports).addDocument(data: [
            "targetType": "message",
            "targetId": message.id,
            "conversationId": conversationId,
            "reportedUserId": message.senderId,
            "reportedUserName": message.senderName,
            "messageText": message.previewText,
            "photoURL": message.photoURL ?? "",
            "context": contextData,
            "reason": reason.rawValue,
            "details": details ?? "",   // what the reporter wrote when choosing "Something else"
            "reporterId": reporterId,
            "status": "open",
            "createdAt": Timestamp(date: .now)
        ])
    }
}
