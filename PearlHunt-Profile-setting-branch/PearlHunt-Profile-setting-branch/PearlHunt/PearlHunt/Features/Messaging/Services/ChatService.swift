import Foundation
import FirebaseFirestore

nonisolated enum ChatCollections {
    static let conversations = "conversations"
    static let messages = "messages"
    static let users = "users"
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
        return conversation
    }

    // MARK: - Messages

    func sendText(_ text: String, in conversation: Conversation, senderId: String, senderName: String) async throws {
        let message = ChatMessage(senderId: senderId, senderName: senderName, kind: .text,
                                  text: text, photoURL: nil, sentAt: .now)
        try await send(message, preview: text, in: conversation)
    }

    func sendPhoto(url: String, in conversation: Conversation, senderId: String, senderName: String) async throws {
        let message = ChatMessage(senderId: senderId, senderName: senderName, kind: .photo,
                                  text: "", photoURL: url, sentAt: .now)
        try await send(message, preview: "📷 Photo", in: conversation)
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

    /// Clears my unread badge for this chat.
    func markRead(conversationId: String, uid: String) async throws {
        try await conversations.document(conversationId).updateData(["unread.\(uid)": 0])
    }

    // MARK: - Group settings

    func setMuted(_ muted: Bool, conversationId: String, uid: String) async throws {
        let change = muted ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid])
        try await conversations.document(conversationId).updateData(["mutedBy": change])
    }

    func renameGroup(conversationId: String, name: String) async throws {
        try await conversations.document(conversationId).updateData(["name": name])
    }

    func leaveGroup(conversationId: String, uid: String) async throws {
        try await conversations.document(conversationId).updateData([
            "memberIds": FieldValue.arrayRemove([uid]),
            "mutedBy": FieldValue.arrayRemove([uid]),
            "unread.\(uid)": FieldValue.delete()
        ])
    }
}
