import SwiftUI
import PhotosUI

/// Prototype: ChatConversation_Hadi_202402220 (+ MessageActions, ReportMessage, BlockedToast)
/// One chat with live messages, photos, replies, and the long-press menu
/// (Reply · Copy · Report message · Block sender).
/// In a group, tap the name at the top (or the ⓘ button) to see the members.
struct ChatView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var store: ChatStore
    @State private var draft = ""
    @FocusState private var isInputFocused: Bool

    // Group info
    @State private var showGroupInfo = false

    // Photos
    @State private var showAttachSheet = false
    @State private var attachChoice: AttachPhotoSheet.Choice?
    @State private var showLibrary = false
    @State private var showCamera = false
    @State private var pickedItem: PhotosPickerItem?
    @State private var viewingPhoto: ChatMessage?

    // Report & block
    @State private var reportingMessage: ChatMessage?
    @State private var blockCandidate: (id: String, name: String)?

    // Activities
    @State private var viewingActivity: ChatActivity?
    @State private var viewingActivityAllowsChat = false
    @State private var openChat: Conversation?

    // Profiles & deleting
    @State private var profileTarget: ProfileTarget?
    @State private var deleteCandidate: ChatMessage?

    init(conversation: Conversation) {
        _store = State(initialValue: ChatStore(conversation: conversation))
    }

    private var myId: String { session.currentUser?.id ?? "" }
    private var conversation: Conversation { store.conversation }
    private var blockList: BlockList { BlockList.shared }

    /// 1-to-1 chat with someone I blocked.
    private var iBlockedOther: Bool {
        guard let other = store.otherMemberId else { return false }
        return blockList.isBlocked(other)
    }

    private var otherName: String {
        conversation.title(me: myId)
    }

    /// While a child screen is open, keep listening (we come back to this chat).
    private var isShowingChild: Bool {
        showGroupInfo || showCamera || showLibrary || viewingPhoto != nil || reportingMessage != nil
            || viewingActivity != nil || openChat != nil || profileTarget != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            topCards
            messagesList
            bottomBar
        }
        // iPad: keep the conversation in a readable column instead of bubbles on opposite screen edges.
        .phAdaptiveWidth()
        .background(Color.phBackground.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if let toast = store.toastMessage {
                ChatToast(text: toast)
                    .padding(.bottom, 76)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.toastMessage)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { header }
            ToolbarItem(placement: .topBarTrailing) { trailingButton }
        }
        .toolbar(.hidden, for: .tabBar)
        .navigationDestination(isPresented: $showGroupInfo) {
            GroupInfoView(store: store) {
                // Left the group → close Group info, then the chat.
                showGroupInfo = false
                Task {
                    try? await Task.sleep(for: .milliseconds(450))
                    dismiss()
                }
            }
        }
        // Photos
        .sheet(isPresented: $showAttachSheet, onDismiss: openAttachChoice) {
            AttachPhotoSheet { choice in attachChoice = choice }
        }
        .photosPicker(isPresented: $showLibrary, selection: $pickedItem, matching: .images)
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await sendPicked(item) }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker(
                onImage: { image in sendPhoto(image) },
                onFinish: { showCamera = false }
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(item: $viewingPhoto) { message in
            ChatPhotoViewer(message: message)
        }
        // Activities
        .sheet(item: $viewingActivity) { activity in
            ChatActivitySummaryView(
                activity: activity,
                onOpenChat: viewingActivityAllowsChat ? { chat in openChat = chat } : nil
            )
        }
        .navigationDestination(item: $openChat) { chat in
            ChatView(conversation: chat)
        }
        // Profiles
        .sheet(item: $profileTarget) { target in
            UserProfileSheet(
                userId: target.id,
                fallbackName: target.name,
                // In a 1-to-1 chat you're already talking to them.
                showsMessageButton: conversation.isGroup,
                onOpenChat: { chat in openChat = chat },
                // 1-to-1 chats: "Mute chat" mutes this chat. (In groups it mutes your 1-to-1 chat with them.)
                chatStore: conversation.isGroup ? nil : store
            )
        }
        // Delete my message
        .alert("Delete message?", isPresented: Binding(
            get: { deleteCandidate != nil },
            set: { if !$0 { deleteCandidate = nil } }
        )) {
            Button("Delete", role: .destructive) {
                if let message = deleteCandidate {
                    Task { await store.delete(message) }
                }
                deleteCandidate = nil
            }
            Button("Cancel", role: .cancel) { deleteCandidate = nil }
        } message: {
            Text("It will be removed for everyone in this chat.")
        }
        // Report & block
        .sheet(item: $reportingMessage) { message in
            ReportMessageSheet(message: message) { reason, details, alsoBlock in
                await store.report(message, reason: reason, details: details, alsoBlock: alsoBlock, reporterId: myId)
            }
        }
        .alert(
            "Block \(blockCandidate?.name ?? "this person")?",
            isPresented: Binding(get: { blockCandidate != nil }, set: { if !$0 { blockCandidate = nil } })
        ) {
            Button("Block", role: .destructive) {
                if let person = blockCandidate {
                    Task { await store.block(userId: person.id, name: person.name) }
                }
                blockCandidate = nil
            }
            Button("Cancel", role: .cancel) { blockCandidate = nil }
        } message: {
            Text("They won't be able to message you, and you won't see their messages in groups. You can unblock them in Profile → Blocked Users.")
        }
        // Live updates
        .task(id: myId) {
            if !myId.isEmpty { store.start(myId: myId) }
        }
        .onDisappear {
            if !isShowingChild { store.stop() }
        }
        .alert("Something went wrong", isPresented: Binding(
            get: { store.errorMessage != nil },
            set: { if !$0 { store.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }

    // MARK: - Header

    @ViewBuilder
    private var header: some View {
        if conversation.isGroup {
            Button { showGroupInfo = true } label: { headerContent }
                .buttonStyle(.plain)
                .accessibilityHint("Shows the group members")
        } else if let other = store.otherMemberId {
            // 1-to-1 and provider chats: tap the name to see their profile.
            Button {
                profileTarget = ProfileTarget(id: other, name: otherName)
            } label: { headerContent }
                .buttonStyle(.plain)
                .accessibilityHint("Shows their profile")
        } else {
            headerContent
        }
    }

    private var headerContent: some View {
        HStack(spacing: 8) {
            ChatAvatar(
                name: conversation.title(me: myId),
                seed: conversation.avatarSeed(me: myId),
                isGroup: conversation.isGroup,
                size: 30
            )
            VStack(alignment: .leading, spacing: 0) {
                Text(conversation.title(me: myId))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                if conversation.isEvent {
                    Text("Event chat · \(conversation.memberIds.count) going")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if conversation.isGroup {
                    Text("\(conversation.memberIds.count) members · tap for info")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                } else if iBlockedOther {
                    Text("Blocked")
                        .font(.caption2)
                        .foregroundStyle(Color.phBrand)
                } else if conversation.isProviderChat {
                    Text(iAmProvider ? "About \(conversation.activity?.title ?? "your activity")" : "Provider")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var trailingButton: some View {
        if conversation.isGroup {
            Button { showGroupInfo = true } label: {
                Image(systemName: "info.circle")
            }
            .accessibilityLabel("Group info")
        } else if let other = store.otherMemberId {
            Menu {
                if iBlockedOther {
                    Button("Unblock \(otherName)") {
                        Task { await store.unblock(userId: other) }
                    }
                } else {
                    Button(role: .destructive) {
                        blockCandidate = (other, otherName)
                    } label: {
                        Label("Block \(otherName)", systemImage: "nosign")
                    }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .accessibilityLabel("More options")
        }
    }

    /// In a provider chat: am I the provider (rather than the Explorer asking)?
    private var iAmProvider: Bool {
        conversation.activity?.providerId == myId
    }

    // MARK: - Top cards (provider chat card, event announcement)

    @ViewBuilder
    private var topCards: some View {
        if conversation.isProviderChat, let activity = conversation.activity {
            VStack(spacing: 8) {
                ChatActivityHeaderCard(activity: activity) {
                    viewingActivityAllowsChat = false
                    viewingActivity = activity
                }
                if !iAmProvider {
                    ChatInfoNote(text: "You can message providers and hosts about their activities without being friends.")
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        } else if conversation.isEvent, let announcement = conversation.announcement {
            ChatAnnouncementBanner(
                announcement: announcement,
                onUnpin: store.isHost(myId) ? { Task { await store.unpin() } } : nil
            )
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
    }

    // MARK: - Messages

    private var messagesList: some View {
        let items = store.visibleMessages
        let lastMineIndex = items.lastIndex { $0.senderId == myId }

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    if items.isEmpty && store.uploadingImage == nil {
                        Text("No messages yet. Say hi! 👋")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 40)
                    }

                    ForEach(Array(items.enumerated()), id: \.element.id) { index, message in
                        if startsNewDay(at: index, in: items) {
                            ChatDayChip(date: message.sentAt)
                        }
                        MessageBubble(
                            message: message,
                            isMine: message.senderId == myId,
                            showSenderName: showsSenderName(at: index, in: items),
                            showStatus: index == lastMineIndex && store.uploadingImage == nil,
                            onPhotoTap: { viewingPhoto = message },
                            onActivityTap: {
                                viewingActivityAllowsChat = true
                                viewingActivity = message.activity
                            },
                            onReplyTap: {
                                guard let target = message.replyTo?.messageId,
                                      items.contains(where: { $0.id == target }) else { return }
                                withAnimation { proxy.scrollTo(target, anchor: .center) }
                            },
                            actions: actions(for: message),
                            onSenderTap: {
                                profileTarget = ProfileTarget(id: message.senderId, name: message.senderName)
                            },
                            replyIsDeleted: message.replyTo.map { reply in
                                items.contains { $0.id == reply.messageId && $0.isDeleted }
                            } ?? false
                        )
                        .id(message.id)
                    }

                    if let image = store.uploadingImage {
                        UploadingPhotoBubble(image: image)
                            .id("uploading")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .onChange(of: items.last?.id) { _, lastId in
                guard let lastId else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo(lastId, anchor: .bottom)
                }
            }
            .onChange(of: store.uploadingImage != nil) { _, isUploading in
                guard isUploading else { return }
                withAnimation(.easeOut(duration: 0.2)) {
                    proxy.scrollTo("uploading", anchor: .bottom)
                }
            }
        }
    }

    private func actions(for message: ChatMessage) -> MessageActions? {
        guard !message.isPending, !message.isDeleted else { return nil }
        let isMine = message.senderId == myId
        return MessageActions(
            onReply: {
                store.replyingTo = message
                isInputFocused = true
            },
            onCopy: { store.copy(message) },
            onReport: isMine ? nil : { reportingMessage = message },
            onBlock: isMine ? nil : { blockCandidate = (message.senderId, message.senderName) },
            onPin: (isMine && store.isHost(myId)) ? { Task { await store.pin(message) } } : nil,
            onDelete: isMine ? { deleteCandidate = message } : nil,
            onEdit: (isMine && message.kind == .text) ? { startEditing(message) } : nil
        )
    }

    private func startsNewDay(at index: Int, in items: [ChatMessage]) -> Bool {
        guard index > 0 else { return true }
        return !Calendar.current.isDate(items[index - 1].sentAt, inSameDayAs: items[index].sentAt)
    }

    /// In groups, show the sender's name above the first of their messages in a row.
    private func showsSenderName(at index: Int, in items: [ChatMessage]) -> Bool {
        let message = items[index]
        guard conversation.isGroup, message.senderId != myId else { return false }
        guard index > 0 else { return true }
        return items[index - 1].senderId != message.senderId || startsNewDay(at: index, in: items)
    }

    // MARK: - Bottom bar

    @ViewBuilder
    private var bottomBar: some View {
        if iBlockedOther {
            blockedBar(
                text: "You blocked \(otherName).",
                buttonTitle: "Unblock"
            ) {
                if let other = store.otherMemberId {
                    Task { await store.unblock(userId: other) }
                }
            }
        } else if store.blockedByOther {
            blockedBar(text: "You can't reply to this conversation.", buttonTitle: nil, action: nil)
        } else {
            VStack(spacing: 0) {
                if let editing = store.editingMessage {
                    editBar(editing)
                } else if let reply = store.replyingTo {
                    replyBar(reply)
                }
                inputBar
            }
        }
    }

    private func blockedBar(text: String, buttonTitle: String?, action: (() -> Void)?) -> some View {
        HStack {
            Image(systemName: "nosign")
                .foregroundStyle(.secondary)
            Text(text)
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            if let buttonTitle, let action {
                Button(buttonTitle, action: action)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .overlay(alignment: .top) { Divider() }
    }

    private func replyBar(_ message: ChatMessage) -> some View {
        HStack(spacing: 10) {
            Capsule()
                .fill(Color.phBrand)
                .frame(width: 3, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text("Replying to \(message.senderId == myId ? "yourself" : message.senderFirstName)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
                Text(message.previewText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                store.replyingTo = nil
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("Cancel reply")
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .background(Color.phBackground)
    }

    /// Shown above the keyboard while editing a message.
    private func editBar(_ message: ChatMessage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "pencil")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color.phBrand)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Editing message")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
                Text(message.text)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            Button {
                cancelEditing()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Cancel editing")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .background(Color.phBackground)
    }

    private func startEditing(_ message: ChatMessage) {
        store.replyingTo = nil
        store.editingMessage = message
        draft = message.text
        isInputFocused = true
    }

    private func cancelEditing() {
        store.editingMessage = nil
        draft = ""
    }

    private var canSend: Bool {
        !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Button {
                isInputFocused = false
                showAttachSheet = true
            } label: {
                Image(systemName: "photo")
                    .font(.system(size: 17))
                    .foregroundStyle(Color.primary)
                    .frame(width: 44, height: 44)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: Circle())
                    .overlay(Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 1))
                    .frame(width: 44, height: 44)        // Apple's minimum tap size
                    .contentShape(Rectangle())
            }
            .disabled(store.uploadingImage != nil)
            .accessibilityLabel("Add a photo")

            TextField("Message…", text: $draft, axis: .vertical)
                .font(.subheadline)
                .lineLimit(1...5)
                .focused($isInputFocused)
                .padding(.vertical, 4)
                .frame(minHeight: 44)
                .padding(.horizontal, 14)
                // Tapping anywhere on the pill starts typing, not only on the text line.
                .contentShape(Capsule())
                .onTapGesture { isInputFocused = true }
                .background(Color(UIColor.secondarySystemGroupedBackground), in: Capsule())
                .overlay(Capsule().stroke(Color.secondary.opacity(0.2), lineWidth: 1))

            Button(action: send) {
                Image(systemName: store.editingMessage == nil ? "paperplane.fill" : "checkmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(canSend ? Color.phBrand : Color.phBrand.opacity(0.4), in: Circle())
                    .frame(width: 44, height: 44)        // Apple's minimum tap size
                    .contentShape(Rectangle())
            }
            .disabled(!canSend)
            .accessibilityLabel(store.editingMessage == nil ? "Send" : "Save edit")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.phBackground)
    }

    // MARK: - Actions

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let user = session.currentUser, let uid = user.id else { return }
        // Editing: save the new text instead of sending a new message.
        if let editing = store.editingMessage {
            store.editingMessage = nil
            draft = ""
            Task {
                let ok = await store.edit(editing, newText: text)
                if !ok {                         // put it back so nothing is lost
                    store.editingMessage = editing
                    draft = text
                }
            }
            return
        }
        draft = ""
        Task {
            let ok = await store.send(text: text, senderId: uid, senderName: user.fullName)
            if !ok { draft = text }   // put the text back so nothing is lost
        }
    }

    /// Runs after the "Add a photo" sheet has closed, so the next screen can open cleanly.
    private func openAttachChoice() {
        guard let choice = attachChoice else { return }
        attachChoice = nil
        switch choice {
        case .camera: showCamera = true
        case .library: showLibrary = true
        }
    }

    private func sendPicked(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            store.errorMessage = "Couldn't load that photo."
            return
        }
        sendPhoto(image)
    }

    private func sendPhoto(_ image: UIImage) {
        guard let user = session.currentUser, let uid = user.id else { return }
        Task { await store.sendPhoto(image, senderId: uid, senderName: user.fullName) }
    }
}
