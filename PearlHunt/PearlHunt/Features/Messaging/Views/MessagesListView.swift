import SwiftUI

/// Prototype: MessagesList_Hadi_202402220 / HostMessages_Hadi_202402220
/// All of the user's chats, updated live.
/// - Normal (`isEmbedded: false`): must be inside a NavigationStack (e.g. the provider Dashboard);
///   uses the navigation bar for the ✏️ button and pushes chats.
/// - Embedded (`isEmbedded: true`): for screens without a navigation bar, like Community → Messages (F8).
///   Shows its own ✏️ row and opens chats full screen.
struct MessagesListView: View {
    var isEmbedded: Bool = false

    @Environment(SessionStore.self) private var session
    @State private var store = ConversationsStore()

    @State private var showNewMessage = false
    @State private var chatToOpenAfterSheet: Conversation?
    @State private var openChat: Conversation?

    private var myId: String { session.currentUser?.id ?? "" }

    /// 1-to-1 chats with someone you blocked are hidden. The block list updates live,
    /// so the chat comes back as soon as you unblock them (Profile → Blocked users).
    /// Group chats stay — the blocked person's messages are hidden inside them instead.
    private var visibleConversations: [Conversation] {
        let blocked = BlockList.shared.blockedIds
        guard !blocked.isEmpty else { return store.conversations }
        return store.conversations.filter { conversation in
            guard !conversation.isGroup, let other = conversation.otherMemberId(me: myId) else { return true }
            return !blocked.contains(other)
        }
    }

    var body: some View {
        let list = VStack(spacing: 0) {
            if isEmbedded { embeddedHeader }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.phBackground.ignoresSafeArea())
            .sheet(isPresented: $showNewMessage, onDismiss: {
                // Open the chat only after the sheet has fully closed (avoids a navigation glitch).
                if let chat = chatToOpenAfterSheet {
                    chatToOpenAfterSheet = nil
                    openChat = chat
                }
            }) {
                NewMessageView { conversation in
                    chatToOpenAfterSheet = conversation
                }
            }
            .task(id: session.currentUser?.id) {
                if let uid = session.currentUser?.id {
                    store.start(uid: uid)
                    BlockList.shared.start(uid: uid)
                }
            }

        if isEmbedded {
            list
                .fullScreenCover(item: $openChat) { conversation in
                    FullScreenChat(conversation: conversation)
                }
        } else {
            list
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showNewMessage = true
                        } label: {
                            Image(systemName: "square.and.pencil")
                        }
                        .accessibilityLabel("New message")
                    }
                }
                .navigationDestination(item: $openChat) { conversation in
                    ChatView(conversation: conversation)
                }
        }
    }

    /// Long-press menu on a chat: Unmute, or Mute for 8 hours / 1 week / Always.
    @ViewBuilder
    private func muteMenu(for conversation: Conversation) -> some View {
        if conversation.isMuted(for: myId) {
            Button {
                setMute(nil, for: conversation)
            } label: {
                Label("Unmute", systemImage: "bell")
            }
            if let description = conversation.muteDescription(for: myId) {
                Text(description)   // e.g. "Muted until 9:30 PM"
            }
        } else {
            Menu {
                ForEach(ChatMuteDuration.allCases) { duration in
                    Button(duration.rawValue) { setMute(duration, for: conversation) }
                }
            } label: {
                Label("Mute", systemImage: "bell.slash")
            }
        }
    }

    private func setMute(_ duration: ChatMuteDuration?, for conversation: Conversation) {
        let uid = myId
        Task { try? await ChatService().setMute(duration, conversationId: conversation.id, uid: uid) }
    }

    /// Embedded mode only: "Chats" label and the new message button (there's no navigation bar).
    private var embeddedHeader: some View {
        HStack {
            Text("Chats")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                showNewMessage = true
            } label: {
                Image(systemName: "square.and.pencil")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.phBrand)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("New message")
        }
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private var content: some View {
        if store.isLoading && session.currentUser != nil {
            ProgressView()
        } else if visibleConversations.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(visibleConversations) { conversation in
                        Button {
                            openChat = conversation
                        } label: {
                            ConversationRow(conversation: conversation, myId: myId)
                        }
                        .buttonStyle(.plain)
                        // Touch and hold a chat to mute it (like WhatsApp).
                        .contextMenu { muteMenu(for: conversation) }

                        Divider().padding(.leading, 68)
                    }
                }
                .padding(.top, 8)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 40))
                .foregroundStyle(Color.phBrand)
            Text("No messages yet")
                .font(.headline)
            Text("Start a chat with a friend or create a group.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Button("New message") { showNewMessage = true }
                .buttonStyle(.borderedProminent)
                .tint(Color.phBrand)
                .padding(.top, 4)
        }
        .padding(32)
    }
}

/// A chat opened full screen from the embedded list, with a back button that closes it.
/// Group info and other chats still open inside it as normal.
struct FullScreenChat: View {
    let conversation: Conversation
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ChatView(conversation: conversation)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 17, weight: .semibold))
                        }
                        .accessibilityLabel("Back")
                    }
                }
        }
        // iPad: the whole chat, including Back and Info, stays in the centred column
        // instead of putting those buttons in the far corners of the screen.
        .phAdaptiveWidth()
        .tint(Color.phBrand)
    }
}

/// One row: avatar, name (+ "Group" tag), preview, time, unread badge / muted.
struct ConversationRow: View {
    let conversation: Conversation
    let myId: String

    /// A 1-to-1 chat with someone I blocked.
    private var isBlocked: Bool {
        guard !conversation.isGroup, let other = conversation.otherMemberId(me: myId) else { return false }
        return BlockList.shared.isBlocked(other)
    }
    private var unread: Int { isBlocked ? 0 : conversation.unreadCount(for: myId) }
    private var isMuted: Bool { conversation.isMuted(for: myId) }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ChatAvatar(
                name: conversation.title(me: myId),
                seed: conversation.avatarSeed(me: myId),
                isGroup: conversation.isGroup,
                size: 40
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(conversation.title(me: myId))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    if let tag = conversation.tag {
                        Text(tag)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.12), in: Capsule())
                    }
                    Spacer(minLength: 8)
                    Text(ChatTime.listLabel(conversation.lastMessageAt))
                        .font(.caption)
                        .foregroundStyle(unread > 0 && !isMuted ? Color.phBrand : Color.secondary)
                }

                HStack(spacing: 6) {
                    Text(isBlocked ? "Blocked" : conversation.preview(me: myId))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    if isMuted {
                        Label("Muted", systemImage: "bell.slash")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else if unread > 0 {
                        Text(unread > 99 ? "99+" : "\(unread)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .frame(minWidth: 18, minHeight: 18)
                            .background(Color.phBrand, in: Capsule())
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(unread > 0 ? "\(unread) unread" : "")
    }
}

#Preview {
    NavigationStack {
        MessagesListView()
            .navigationTitle("Messages")
    }
    .environment(SessionStore())
}
