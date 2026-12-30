import Foundation
import UIKit
import FirebaseFirestore
import Observation

/// Drives one open chat: live messages, sending text/photos, replies, reporting,
/// blocking, group settings, and clearing the unread badge.
@MainActor
@Observable
final class ChatStore {
    private(set) var conversation: Conversation
    private(set) var messages: [ChatMessage] = []
    /// The photo currently being uploaded (shown with a spinner at the bottom of the chat).
    private(set) var uploadingImage: UIImage?
    /// The message the user is replying to (shown above the message bar).
    var replyingTo: ChatMessage?
    /// The message I'm editing (the input bar shows "Editing message").
    var editingMessage: ChatMessage?
    /// In a 1-to-1 chat: the other person has blocked me, so I can't send.
    private(set) var blockedByOther = false
    /// Short confirmation shown at the bottom, e.g. after a report.
    var toastMessage: String?
    var errorMessage: String?

    private let service = ChatService()
    private let blockService = BlockService()
    private let uploader = ChatPhotoUploader()
    @ObservationIgnored private var messagesListener: ListenerRegistration?
    @ObservationIgnored private var conversationListener: ListenerRegistration?
    @ObservationIgnored private var myId: String?

    init(conversation: Conversation) {
        self.conversation = conversation
    }

    /// Messages to show: blocked people's messages are hidden in groups.
    var visibleMessages: [ChatMessage] {
        guard conversation.isGroup else { return messages }
        let blocked = BlockList.shared.blockedIds
        guard !blocked.isEmpty else { return messages }
        return messages.filter { !blocked.contains($0.senderId) }
    }

    /// In a 1-to-1 chat: the other person's uid.
    var otherMemberId: String? {
        guard !conversation.isGroup, let myId else { return nil }
        return conversation.otherMemberId(me: myId)
    }

    // MARK: - Live updates

    func start(myId: String) {
        guard messagesListener == nil else { return }
        self.myId = myId
        BlockList.shared.start(uid: myId)
        let id = conversation.id

        messagesListener = service.listenToMessages(in: id) { [weak self] items in
            guard let self else { return }
            Task { @MainActor in
                self.messages = items
            }
        }

        conversationListener = service.listenToConversation(id: id) { [weak self] updated in
            guard let self else { return }
            Task { @MainActor in
                self.conversation = updated
                // A new message arrived while I'm looking at the chat → it's already read.
                self.markReadIfNeeded()
            }
        }

        markReadIfNeeded()

        if let other = conversation.isGroup ? nil : conversation.otherMemberId(me: myId) {
            Task {
                blockedByOther = await blockService.hasBlocked(userId: other, target: myId)
            }
        }
    }

    func stop() {
        messagesListener?.remove()
        messagesListener = nil
        conversationListener?.remove()
        conversationListener = nil
    }

    private func markReadIfNeeded() {
        guard let myId, conversation.unreadCount(for: myId) > 0 else { return }
        let id = conversation.id
        Task { try? await service.markRead(conversationId: id, uid: myId) }
    }

    // MARK: - Sending

    private func takeReply() -> ChatMessage.ReplyPreview? {
        defer { replyingTo = nil }
        guard let message = replyingTo else { return nil }
        return ChatMessage.ReplyPreview(messageId: message.id,
                                        senderName: message.senderName,
                                        text: String(message.previewText.prefix(140)))
    }

    /// Returns false if sending failed (so the view can put the text back).
    func send(text: String, senderId: String, senderName: String) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let reply = takeReply()
        do {
            try await service.sendText(trimmed, in: conversation, senderId: senderId,
                                       senderName: senderName, replyTo: reply)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Compress → upload to Cloudinary → save a photo message.
    func sendPhoto(_ image: UIImage, senderId: String, senderName: String) async {
        guard uploadingImage == nil else { return }
        guard let data = ChatImageCompressor.jpegData(from: image) else {
            errorMessage = "Couldn't read that photo."
            return
        }
        let reply = takeReply()
        uploadingImage = image
        defer { uploadingImage = nil }
        do {
            // The team's CloudinaryConfig (Services/Cloudinary/CloudinaryConfig.swift).
            let url = try await uploader.upload(jpegData: data,
                                                cloudName: CloudinaryConfig.cloudName,
                                                uploadPreset: CloudinaryConfig.uploadPreset)
            try await service.sendPhoto(url: url, in: conversation, senderId: senderId,
                                        senderName: senderName, replyTo: reply)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Saves new text for one of my own text messages. Returns false if it failed
    /// (so the view can put the text back).
    func edit(_ message: ChatMessage, newText: String) async -> Bool {
        let trimmed = newText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        guard trimmed != message.text else { return true }   // nothing changed
        do {
            try await service.editMessage(message, newText: trimmed, in: conversation,
                                          isLatest: messages.last?.id == message.id)
            showToast("Message edited")
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Deletes one of my own messages for everyone in the chat.
    func delete(_ message: ChatMessage) async {
        if replyingTo?.id == message.id { replyingTo = nil }
        if editingMessage?.id == message.id { editingMessage = nil }
        do {
            try await service.deleteMessage(message, in: conversation,
                                            isLatest: messages.last?.id == message.id)
            showToast("Message deleted")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func copy(_ message: ChatMessage) {
        switch message.kind {
        case .text: UIPasteboard.general.string = message.text
        case .photo: UIPasteboard.general.string = message.photoURL
        case .activity: UIPasteboard.general.string = message.previewText
        }
        showToast("Copied")
    }

    // MARK: - Report & block

    /// Up to 5 messages around the reported one (3 before, 1 after), plus the message itself.
    private func context(around message: ChatMessage) -> [ChatMessage] {
        guard let index = messages.firstIndex(where: { $0.id == message.id }) else { return [message] }
        let start = max(0, index - 3)
        let end = min(messages.count - 1, index + 1)
        return Array(messages[start...end])
    }

    func report(_ message: ChatMessage, reason: MessageReportReason, details: String? = nil,
                alsoBlock: Bool, reporterId: String) async {
        do {
            try await service.reportMessage(message, in: conversation.id, reason: reason, details: details,
                                            reporterId: reporterId, context: context(around: message))
            if alsoBlock {
                try await BlockList.shared.block(message.senderId)
                showToast("Thanks — our team will review this message. The sender is blocked.")
            } else {
                showToast("Thanks — our team will review this message.")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func block(userId: String, name: String) async {
        do {
            try await BlockList.shared.block(userId)
            if replyingTo?.senderId == userId { replyingTo = nil }
            showToast("\(name.split(separator: " ").first.map(String.init) ?? name) is blocked.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unblock(userId: String) async {
        do {
            try await BlockList.shared.unblock(userId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func showToast(_ text: String) {
        toastMessage = text
        Task {
            try? await Task.sleep(for: .seconds(3))
            if toastMessage == text { toastMessage = nil }
        }
    }

    // MARK: - Event chats

    /// Is this person the host of this event chat?
    func isHost(_ uid: String) -> Bool {
        conversation.isEvent && conversation.createdBy == uid
    }

    func pin(_ message: ChatMessage) async {
        do {
            try await service.pinAnnouncement(message, in: conversation.id)
            showToast("Pinned as announcement")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unpin() async {
        do {
            try await service.unpinAnnouncement(in: conversation.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Group settings

    /// Mute for 8 hours, 1 week or Always — or `nil` to unmute.
    func setMute(_ duration: ChatMuteDuration?, uid: String) async {
        do {
            try await service.setMute(duration, conversationId: conversation.id, uid: uid)
            showToast(duration.map { $0 == .always ? "Muted" : "Muted for \($0.rawValue)" } ?? "Unmuted")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func rename(to name: String) async {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != conversation.name else { return }
        do {
            try await service.renameGroup(conversationId: conversation.id, name: trimmed)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func addMembers(_ members: [ChatContact]) async {
        do {
            try await service.addMembers(members, to: conversation.id)
            // F5 notifications inbox: tell the new members.
            let adder = myId.flatMap { conversation.memberNames[$0] } ?? "Someone"
            let chatName = conversation.event?.title ?? conversation.name ?? "a group"
            for member in members {
                try? await NotificationService().send(to: member.id, kind: conversation.isEvent ? .event : .group,
                                                      title: "\(adder) added you to \(chatName)")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeMember(_ uid: String) async {
        do {
            try await service.removeMember(uid, from: conversation.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Returns true when the user has left (the view then closes the chat).
    func leaveGroup(uid: String) async -> Bool {
        // Stop listening first — after leaving we're no longer allowed to read this chat.
        stop()
        do {
            try await service.leaveGroup(conversationId: conversation.id, uid: uid)
            return true
        } catch {
            errorMessage = error.localizedDescription
            start(myId: uid)
            return false
        }
    }
}
