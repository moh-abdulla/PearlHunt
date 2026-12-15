import Foundation
import UIKit
import FirebaseFirestore
import Observation

/// Drives one open chat: live messages, sending text/photos, group settings, unread badge.
@MainActor
@Observable
final class ChatStore {
    private(set) var conversation: Conversation
    private(set) var messages: [ChatMessage] = []
    /// The photo currently being uploaded (shown with a spinner at the bottom of the chat).
    private(set) var uploadingImage: UIImage?
    var errorMessage: String?

    private let service = ChatService()
    private let uploader = ChatPhotoUploader()
    @ObservationIgnored private var messagesListener: ListenerRegistration?
    @ObservationIgnored private var conversationListener: ListenerRegistration?
    @ObservationIgnored private var myId: String?

    init(conversation: Conversation) {
        self.conversation = conversation
    }

    // MARK: - Live updates

    func start(myId: String) {
        guard messagesListener == nil else { return }
        self.myId = myId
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

    /// Returns false if sending failed (so the view can put the text back).
    func send(text: String, senderId: String, senderName: String) async -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return true }
        do {
            try await service.sendText(trimmed, in: conversation, senderId: senderId, senderName: senderName)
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
        uploadingImage = image
        defer { uploadingImage = nil }
        do {
            // The team's CloudinaryConfig (Services/Cloudinary/CloudinaryConfig.swift).
            let url = try await uploader.upload(jpegData: data,
                                                cloudName: CloudinaryConfig.cloudName,
                                                uploadPreset: CloudinaryConfig.uploadPreset)
            try await service.sendPhoto(url: url, in: conversation, senderId: senderId, senderName: senderName)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Group settings

    func setMuted(_ muted: Bool, uid: String) async {
        do {
            try await service.setMuted(muted, conversationId: conversation.id, uid: uid)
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
