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

    // Round 2: search, archive, delete, pin limit
    @State private var search = ""
    @State private var showArchived = false
    @State private var deleteCandidate: Conversation?
    @State private var showPinLimit = false

    private var myId: String { session.currentUser?.id ?? "" }

    /// Chats you can see: not blocked 1-to-1s, not deleted from your list.
    /// (1-to-1 chats with someone you blocked come back as soon as you unblock them.)
    private var availableConversations: [Conversation] {
        let blocked = BlockList.shared.blockedIds
        return store.conversations.filter { conversation in
            if conversation.isHidden(for: myId) { return false }
            guard !conversation.isGroup, let other = conversation.otherMemberId(me: myId) else { return true }
            return !blocked.contains(other)
        }
    }

    /// Main list: pinned first (newest pin on top), then the rest by latest message. Archived chats aren't here.
    private var mainConversations: [Conversation] {
        let chats = matchingSearch(availableConversations.filter { !$0.isArchived(for: myId) })
        let pinned = chats.filter { $0.isPinned(for: myId) }
            .sorted { ($0.pinnedAt?[myId] ?? .distantPast) > ($1.pinnedAt?[myId] ?? .distantPast) }
        return pinned + chats.filter { !$0.isPinned(for: myId) }
    }

    private var archivedConversations: [Conversation] {
        availableConversations.filter { $0.isArchived(for: myId) }
    }

    /// Search by chat name, member names and the last message.
    private func matchingSearch(_ chats: [Conversation]) -> [Conversation] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return chats }
        return chats.filter { chat in
            chat.title(me: myId).localizedCaseInsensitiveContains(query)
                || chat.memberNames.values.contains { $0.localizedCaseInsensitiveContains(query) }
                || (chat.lastMessageText ?? "").localizedCaseInsensitiveContains(query)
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
            .sheet(isPresented: $showNewMessage, onDismiss: openChatAfterSheet) {
                NewMessageView { conversation in
                    chatToOpenAfterSheet = conversation
                }
            }
            .sheet(isPresented: $showArchived, onDismiss: openChatAfterSheet) {
                ArchivedChatsSheet(chats: archivedConversations, myId: myId) { chat in
                    chatToOpenAfterSheet = chat
                    showArchived = false
                }
            }
            .alert("Delete this chat?", isPresented: Binding(
                get: { deleteCandidate != nil }, set: { if !$0 { deleteCandidate = nil } }
            )) {
                Button("Delete chat", role: .destructive) {
                    if let chat = deleteCandidate { ChatListActions.delete(chat, uid: myId) }
                    deleteCandidate = nil
                }
                Button("Cancel", role: .cancel) { deleteCandidate = nil }
            } message: {
                Text("It's removed from your list only. Other people keep the chat, and it comes back if someone sends a new message.")
            }
            .alert("You can pin up to 3 chats", isPresented: $showPinLimit) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Unpin a chat to pin this one.")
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

    /// Open a chat only after a sheet has fully closed (avoids a navigation glitch).
    private func openChatAfterSheet() {
        if let chat = chatToOpenAfterSheet {
            chatToOpenAfterSheet = nil
            openChat = chat
        }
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
        } else if availableConversations.isEmpty {
            emptyState
        } else {
            List {
                // Search chats
                ChatSearchField(placeholder: "Search chats", text: $search)
                    .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                // Archived (N)
                if !archivedConversations.isEmpty && search.isEmpty {
                    Button { showArchived = true } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "archivebox")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 40)
                            Text("Archived")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.primary)
                            Spacer()
                            Text("\(archivedConversations.count)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .accessibilityHint("Shows \(archivedConversations.count) archived chats")
                }

                if mainConversations.isEmpty {
                    Text(search.isEmpty ? "All your chats are archived." : "No chats match \"\(search)\".")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }

                ForEach(mainConversations) { conversation in
                    chatRow(conversation)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    /// One chat in the list: tap to open, swipe for quick actions, touch and hold for a preview + menu.
    private func chatRow(_ conversation: Conversation) -> some View {
        Button {
            openChat = conversation
        } label: {
            ConversationRow(conversation: conversation, myId: myId)
        }
        .buttonStyle(.plain)
        .listRowInsets(EdgeInsets())
        .listRowBackground(Color.clear)
        .alignmentGuide(.listRowSeparatorLeading) { _ in 68 }
        // Swipe right: Pin, Mark as unread
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                togglePin(conversation)
            } label: {
                Label(conversation.isPinned(for: myId) ? "Unpin" : "Pin",
                      systemImage: conversation.isPinned(for: myId) ? "pin.slash.fill" : "pin.fill")
            }
            .tint(.orange)
            Button {
                ChatListActions.setUnread(!conversation.showsUnread(for: myId), conversation, uid: myId)
            } label: {
                Label(conversation.showsUnread(for: myId) ? "Read" : "Unread",
                      systemImage: conversation.showsUnread(for: myId) ? "envelope.open.fill" : "envelope.badge.fill")
            }
            .tint(.blue)
        }
        // Swipe left: Archive, Delete
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button {
                ChatListActions.setArchived(true, conversation, uid: myId)
            } label: {
                Label("Archive", systemImage: "archivebox.fill")
            }
            .tint(.gray)
            Button(role: .destructive) {
                deleteCandidate = conversation
            } label: {
                Label("Delete", systemImage: "trash.fill")
            }
        }
        // Touch and hold: read the last messages without opening the chat (it stays unread).
        .contextMenu {
            Button("Open chat", systemImage: "bubble.left") { openChat = conversation }
            Button(conversation.isPinned(for: myId) ? "Unpin" : "Pin",
                   systemImage: conversation.isPinned(for: myId) ? "pin.slash" : "pin") {
                togglePin(conversation)
            }
            muteMenu(for: conversation)
            if conversation.showsUnread(for: myId) {
                Button("Mark as read", systemImage: "envelope.open") {
                    ChatListActions.setUnread(false, conversation, uid: myId)
                }
            } else {
                Button("Mark as unread", systemImage: "envelope.badge") {
                    ChatListActions.setUnread(true, conversation, uid: myId)
                }
            }
            Button("Archive", systemImage: "archivebox") {
                ChatListActions.setArchived(true, conversation, uid: myId)
            }
            Button("Delete chat", systemImage: "trash", role: .destructive) {
                deleteCandidate = conversation
            }
        } preview: {
            ChatPreviewCard(conversation: conversation, myId: myId)
        }
    }

    private func togglePin(_ conversation: Conversation) {
        let pinning = !conversation.isPinned(for: myId)
        let pinnedCount = availableConversations.filter { $0.isPinned(for: myId) }.count
        if pinning && pinnedCount >= 3 {
            showPinLimit = true
            return
        }
        ChatListActions.setPinned(pinning, conversation, uid: myId)
    }

    /// Mute for 8 hours / 1 day / 1 week / Always, or Unmute.
    @ViewBuilder
    private func muteMenu(for conversation: Conversation) -> some View {
        if conversation.isMuted(for: myId) {
            Button {
                ChatListActions.setMute(nil, conversation, uid: myId)
            } label: {
                Label(conversation.muteDescription(for: myId).map { "Unmute (\($0))" } ?? "Unmute",
                      systemImage: "bell")
            }
        } else {
            Menu {
                ForEach(ChatMuteDuration.allCases) { duration in
                    Button(duration.rawValue) { ChatListActions.setMute(duration, conversation, uid: myId) }
                }
            } label: {
                Label("Mute", systemImage: "bell.slash")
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

/// The chat-list actions (each only changes the list for the person doing it).
enum ChatListActions {
    static func setPinned(_ pinned: Bool, _ chat: Conversation, uid: String) {
        Task { try? await ChatService().setPinned(pinned, conversationId: chat.id, uid: uid) }
    }
    static func setArchived(_ archived: Bool, _ chat: Conversation, uid: String) {
        Task { try? await ChatService().setArchived(archived, conversationId: chat.id, uid: uid) }
    }
    /// "Mark as unread" adds a dot; "Mark as read" clears it and the unread count.
    static func setUnread(_ unread: Bool, _ chat: Conversation, uid: String) {
        Task {
            if unread {
                try? await ChatService().setMarkedUnread(true, conversationId: chat.id, uid: uid)
            } else {
                try? await ChatService().markRead(conversationId: chat.id, uid: uid)
            }
        }
    }
    static func setMute(_ duration: ChatMuteDuration?, _ chat: Conversation, uid: String) {
        Task { try? await ChatService().setMute(duration, conversationId: chat.id, uid: uid) }
    }
    static func delete(_ chat: Conversation, uid: String) {
        Task { try? await ChatService().hideChat(conversationId: chat.id, uid: uid) }
    }
}

/// Long-press preview: the last few messages, without opening the chat (so it stays unread).
struct ChatPreviewCard: View {
    let conversation: Conversation
    let myId: String
    @State private var messages: [ChatMessage] = []
    @State private var isLoading = true

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                ChatAvatar(name: conversation.title(me: myId), seed: conversation.avatarSeed(me: myId),
                           isGroup: conversation.isGroup,
                           photoURL: conversation.isGroup ? conversation.photoURL : nil, size: 32)
                Text(conversation.title(me: myId))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer()
            }
            .padding(12)
            Divider()
            VStack(spacing: 6) {
                if isLoading {
                    ProgressView().padding(.top, 30)
                } else if messages.isEmpty {
                    Text("No messages yet").font(.footnote).foregroundStyle(.secondary).padding(.top, 30)
                }
                ForEach(messages) { message in
                    let isMine = message.senderId == myId
                    Text(conversation.isGroup && !isMine
                         ? "\(message.senderFirstName): \(message.previewText)" : message.previewText)
                        .font(.footnote)
                        .foregroundStyle(isMine ? Color.white : Color.primary)
                        .lineLimit(3)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(isMine ? Color.phBrand : Color(UIColor.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
        }
        .frame(width: 320, height: 420)
        .background(Color.phBackground)
        .task {
            messages = (try? await ChatService().fetchRecentMessages(in: conversation.id)) ?? []
            isLoading = false
        }
    }
}

/// "Archived" — swipe a chat to unarchive it. New messages don't bring chats back out (like WhatsApp).
struct ArchivedChatsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let chats: [Conversation]
    let myId: String
    let onOpen: (Conversation) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if chats.isEmpty {
                    ContentUnavailableView("No archived chats", systemImage: "archivebox",
                                           description: Text("Swipe left on a chat and tap Archive to move it here."))
                } else {
                    List {
                        ForEach(chats) { chat in
                            Button { onOpen(chat) } label: {
                                ConversationRow(conversation: chat, myId: myId)
                            }
                            .buttonStyle(.plain)
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .swipeActions(edge: .trailing) {
                                Button {
                                    ChatListActions.setArchived(false, chat, uid: myId)
                                } label: {
                                    Label("Unarchive", systemImage: "tray.and.arrow.up.fill")
                                }
                                .tint(.blue)
                            }
                            .contextMenu {
                                Button("Unarchive", systemImage: "tray.and.arrow.up") {
                                    ChatListActions.setArchived(false, chat, uid: myId)
                                }
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color.phBackground.ignoresSafeArea())
            .navigationTitle("Archived")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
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
    private var markedUnread: Bool { !isBlocked && unread == 0 && conversation.isMarkedUnread(for: myId) }
    private var isPinned: Bool { conversation.isPinned(for: myId) }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ChatAvatar(
                name: conversation.title(me: myId),
                seed: conversation.avatarSeed(me: myId),
                isGroup: conversation.isGroup,
                photoURL: conversation.isGroup ? conversation.photoURL : nil,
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
                    if isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .rotationEffect(.degrees(45))
                            .accessibilityLabel("Pinned")
                    }
                    if isMuted {
                        Label("Muted", systemImage: "bell.slash")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    } else if markedUnread {
                        Circle()
                            .fill(Color.phBrand)
                            .frame(width: 12, height: 12)
                            .accessibilityLabel("Marked as unread")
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
