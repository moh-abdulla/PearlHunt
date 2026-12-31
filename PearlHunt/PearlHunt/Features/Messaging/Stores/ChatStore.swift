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
    /// 1-to-1 chats: when the other person was last active (nil = unknown).
    private(set) var otherLastActive: Date?
    /// How many messages were unread when the chat opened (for the "Unread messages" line).
    private(set) var unreadOnOpen = 0

    private let service = ChatService()
    private let blockService = BlockService()
    private let uploader = ChatPhotoUploader()
    @ObservationIgnored private var messagesListener: ListenerRegistration?
    @ObservationIgnored private var conversationListener: ListenerRegistration?
    @ObservationIgnored private var myId: String?
    @ObservationIgnored private var presenceListener: ListenerRegistration?
    @ObservationIgnored private var heartbeat: Task<Void, Never>?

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
        if self.myId == nil { unreadOnOpen = conversation.unreadCount(for: myId) }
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

        // Record that I've opened the chat (for "Seen" receipts), even with nothing unread.
        Task { try? await service.markRead(conversationId: id, uid: myId) }

        if let other = conversation.isGroup ? nil : conversation.otherMemberId(me: myId) {
            Task {
                blockedByOther = await blockService.hasBlocked(userId: other, target: myId)
            }
            // "online" / "last seen …" under their name.
            presenceListener = service.listenToPresence(of: other) { [weak self] date in
                Task { @MainActor [weak self] in self?.otherLastActive = date }
            }
        }

        // While the chat is open I'm "online" (updated once a minute — light on Firebase usage).
        heartbeat = Task { [service] in
            while !Task.isCancelled {
                await service.touchPresence(uid: myId)
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    /// A new 1-to-1 chat only exists in Firestore once the first message is sent. The listeners
    /// started before that were refused (no permission yet), so they're started again here,
    /// otherwise the first message wouldn't show until the chat is reopened.
    private func restartListenersAfterFirstMessage() {
        guard messages.isEmpty, let myId else { return }
        stop()
        start(myId: myId)
    }

    func stop() {
        messagesListener?.remove()
        messagesListener = nil
        conversationListener?.remove()
        conversationListener = nil
        presenceListener?.remove()
        presenceListener = nil
        heartbeat?.cancel()
        heartbeat = nil
    }

    // MARK: - Read receipts, unread line, online

    /// The first message I hadn't read when I opened the chat ("Unread messages" goes above it).
    var firstUnreadMessageId: String? {
        guard unreadOnOpen > 0, let myId else { return nil }
        let fromOthers = messages.filter { $0.senderId != myId }
        guard fromOthers.count >= unreadOnOpen else { return fromOthers.first?.id }
        return fromOthers[fromOthers.count - unreadOnOpen].id
    }

    /// "Seen" (1-to-1) or "Seen by 3" (groups) for one of my messages, or nil if nobody has yet.
    func seenLabel(for message: ChatMessage) -> String? {
        guard let myId, !message.isPending else { return nil }
        let readers = conversation.readers(of: message, me: myId)
        guard !readers.isEmpty else { return nil }
        if !conversation.isGroup { return "Seen" }
        let others = conversation.memberIds.count - 1
        return readers.count >= others ? "Seen by everyone" : "Seen by \(readers.count)"
    }

    /// "online" or "last seen today at 9:41" for 1-to-1 chats.
    var presenceText: String? {
        guard let date = otherLastActive else { return nil }
        if Date.now.timeIntervalSince(date) < 120 { return "online" }
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) { return "last seen today at \(time)" }
        if calendar.isDateInYesterday(date) { return "last seen yesterday at \(time)" }
        return "last seen \(date.formatted(.dateTime.day().month(.abbreviated)))"
    }

    // MARK: - Reactions, stars, pins, forwarding

    /// Tapping the same emoji again removes it.
    func react(_ emoji: String, to message: ChatMessage) async {
        guard let myId else { return }
        let new: String? = message.reaction(of: myId) == emoji ? nil : emoji
        do {
            try await service.setReaction(new, messageId: message.id, conversationId: conversation.id, uid: myId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func toggleStar(_ message: ChatMessage) async {
        guard let myId else { return }
        let starring = !message.isStarred(by: myId)
        do {
            try await service.setStarred(starring, messageId: message.id, conversationId: conversation.id, uid: myId)
            showToast(starring ? "Message starred" : "Removed from starred")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Starred messages in this chat (mine to see only), newest first.
    var starredMessages: [ChatMessage] {
        guard let myId else { return [] }
        return messages.filter { $0.isStarred(by: myId) && !$0.isDeleted }.reversed()
    }

    func pinMessage(_ message: ChatMessage) async {
        do {
            try await service.pinMessage(message, in: conversation.id)
            showToast("Message pinned")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func unpinMessage() async {
        do {
            try await service.unpinMessage(in: conversation.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Sends the message to each chosen chat. Returns how many it went to.
    func forward(_ message: ChatMessage, to chats: [Conversation], senderId: String, senderName: String) async -> Int {
        var sent = 0
        for chat in chats {
            do {
                try await service.forward(message, to: chat, senderId: senderId, senderName: senderName)
                sent += 1
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        if sent > 0 { showToast(sent == 1 ? "Forwarded" : "Forwarded to \(sent) chats") }
        return sent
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
    /// `mentioned` = uids picked from the @ list; only the ones still in the text are kept.
    func send(text: String, senderId: String, senderName: String, mentioned: Set<String> = []) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        let reply = takeReply()
        let mentions = mentioned.filter { uid in
            guard let name = conversation.memberNames[uid] else { return false }
            return trimmed.contains("@\(Self.mentionName(name))")
        }
        let everyone = trimmed.localizedCaseInsensitiveContains("@everyone")
            && conversation.can(senderId, .mentionEveryone)
        do {
            try await service.sendText(trimmed, in: conversation, senderId: senderId, senderName: senderName,
                                       replyTo: reply, mentions: Array(mentions), mentionsEveryone: everyone)
            restartListenersAfterFirstMessage()
            await notifyMentions(Array(mentions), everyone: everyone, senderId: senderId,
                                 senderName: senderName, text: trimmed)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// How a member's name is written after @ (their first name, no spaces).
    static func mentionName(_ fullName: String) -> String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }

    /// Mentioned people get a notification in their inbox, even if they muted the chat.
    private func notifyMentions(_ uids: [String], everyone: Bool, senderId: String, senderName: String, text: String) async {
        guard conversation.isGroup else { return }
        let targets = everyone ? conversation.memberIds : uids
        let chatName = conversation.event?.title ?? conversation.name ?? "a group"
        for uid in Set(targets) where uid != senderId {
            try? await NotificationService().send(to: uid, kind: .message,
                                                  title: "\(senderName) mentioned you in \(chatName)",
                                                  body: String(text.prefix(120)))
        }
    }

    // MARK: - Polls

    func sendPoll(_ poll: ChatPoll, senderId: String, senderName: String) async {
        do {
            try await service.sendPoll(poll, in: conversation, senderId: senderId, senderName: senderName)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Tap an option: single-choice polls switch your vote; multi-choice polls add/remove it.
    func vote(_ option: Int, on message: ChatMessage) async {
        guard let myId, let poll = message.poll else { return }
        var mine = message.myVotes(myId)
        if mine.contains(option) {
            mine.removeAll { $0 == option }
        } else if poll.allowsMultiple {
            mine.append(option)
        } else {
            mine = [option]
        }
        do {
            try await service.setVotes(mine.sorted(), messageId: message.id, conversationId: conversation.id, uid: myId)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Group admins, photo, settings

    func setAdmin(_ isAdmin: Bool, uid: String) async {
        do {
            try await service.setAdmin(isAdmin, uid: uid, conversationId: conversation.id)
            let name = conversation.memberNames[uid].map(Self.mentionName) ?? "They"
            showToast(isAdmin ? "\(name) is now an admin" : "\(name) is no longer an admin")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Compress → upload to Cloudinary → save as the group photo.
    func setGroupPhoto(_ image: UIImage) async {
        guard let data = ChatImageCompressor.jpegData(from: image) else {
            errorMessage = "Couldn't read that photo."
            return
        }
        do {
            let url = try await uploader.upload(jpegData: data,
                                                cloudName: CloudinaryConfig.cloudName,
                                                uploadPreset: CloudinaryConfig.uploadPreset,
                                                folder: "pearlhunt/groups")
            try await service.setGroupPhoto(url, conversationId: conversation.id)
            showToast("Group photo updated")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeGroupPhoto() async {
        do {
            try await service.setGroupPhoto(nil, conversationId: conversation.id)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveSettings(_ settings: GroupSettings) async {
        do {
            try await service.setGroupSettings(settings, conversationId: conversation.id)
        } catch {
            errorMessage = error.localizedDescription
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
            restartListenersAfterFirstMessage()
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
        case .activity, .poll: UIPasteboard.general.string = message.previewText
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
