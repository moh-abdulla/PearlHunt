import SwiftUI

/// Prototype: MessagesList_Hadi_202402220 / HostMessages_Hadi_202402220
/// All of the user's chats, updated live. Must be inside a NavigationStack.
struct MessagesListView: View {
    @Environment(SessionStore.self) private var session
    @State private var store = ConversationsStore()

    @State private var showNewMessage = false
    @State private var chatToOpenAfterSheet: Conversation?
    @State private var openChat: Conversation?

    private var myId: String { session.currentUser?.id ?? "" }

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.phBackground.ignoresSafeArea())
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
            .navigationDestination(item: $openChat) { conversation in
                ChatView(conversation: conversation)
            }
            .task(id: session.currentUser?.id) {
                if let uid = session.currentUser?.id {
                    store.start(uid: uid)
                    BlockList.shared.start(uid: uid)
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        if store.isLoading && session.currentUser != nil {
            ProgressView()
        } else if store.conversations.isEmpty {
            emptyState
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(store.conversations) { conversation in
                        Button {
                            openChat = conversation
                        } label: {
                            ConversationRow(conversation: conversation, myId: myId)
                        }
                        .buttonStyle(.plain)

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
