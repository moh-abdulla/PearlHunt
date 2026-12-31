import SwiftUI

/// A small red dot that appears only when the signed-in user has unread messages
/// (muted chats and blocked people don't count). Used on the provider Dashboard's envelope.
struct UnreadMessagesDot: View {
    @Environment(SessionStore.self) private var session
    @State private var store = ConversationsStore()
    var size: CGFloat = 9

    private var unread: Int {
        guard let uid = session.currentUser?.id else { return 0 }
        let blocked = BlockList.shared.blockedIds
        return store.conversations.reduce(0) { total, chat in
            // Muted, archived and deleted chats don't count (like WhatsApp).
            if chat.isMuted(for: uid) || chat.isArchived(for: uid) || chat.isHidden(for: uid) { return total }
            if !chat.isGroup, let other = chat.otherMemberId(me: uid), blocked.contains(other) { return total }
            return total + chat.unreadCount(for: uid)
        }
    }

    var body: some View {
        Circle()
            .fill(Color.phBrand)
            .frame(width: size, height: size)
            .opacity(unread > 0 ? 1 : 0)
            .accessibilityHidden(true)
            .task(id: session.currentUser?.id) {
                if let uid = session.currentUser?.id {
                    store.start(uid: uid)
                    BlockList.shared.start(uid: uid)
                }
            }
    }
}
