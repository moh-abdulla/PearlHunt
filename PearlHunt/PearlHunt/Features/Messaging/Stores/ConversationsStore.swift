import Foundation
import FirebaseFirestore
import Observation

/// Keeps the messages list up to date in real time.
@MainActor
@Observable
final class ConversationsStore {
    private(set) var conversations: [Conversation] = []
    private(set) var isLoading = true

    private let service = ChatService()
    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var listeningUid: String?

    /// Total unread across all chats (handy for a tab badge later).
    func totalUnread(for uid: String) -> Int {
        conversations.reduce(0) { $0 + ($1.isMuted(for: uid) || $1.isArchived(for: uid) ? 0 : $1.unreadCount(for: uid)) }
    }

    func start(uid: String) {
        guard listeningUid != uid else { return }
        stop()
        listeningUid = uid
        listener = service.listenToConversations(for: uid) { [weak self] items in
            guard let self else { return }
            Task { @MainActor in
                self.conversations = items
                self.isLoading = false
            }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
        listeningUid = nil
    }
}
