import SwiftUI
import PhotosUI

/// Prototype: ChatConversation_Hadi_202402220
/// One chat with live messages, photos, and the message bar.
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

    init(conversation: Conversation) {
        _store = State(initialValue: ChatStore(conversation: conversation))
    }

    private var myId: String { session.currentUser?.id ?? "" }
    private var conversation: Conversation { store.conversation }

    /// Index of my most recent message — that's where "Sending… / Sent" shows.
    private var lastMineIndex: Int? {
        store.messages.lastIndex { $0.senderId == myId }
    }

    /// While a child screen is open, keep listening (we come back to this chat).
    private var isShowingChild: Bool {
        showGroupInfo || showCamera || showLibrary || viewingPhoto != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            messagesList
            inputBar
        }
        .background(Color.phBackground.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .principal) { header }
            if conversation.isGroup {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showGroupInfo = true } label: {
                        Image(systemName: "info.circle")
                    }
                    .accessibilityLabel("Group info")
                }
            }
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
                if conversation.isGroup {
                    Text("\(conversation.memberIds.count) members · tap for info")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Messages

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 8) {
                    if store.messages.isEmpty && store.uploadingImage == nil {
                        Text("No messages yet. Say hi! 👋")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .padding(.top, 40)
                    }

                    ForEach(Array(store.messages.enumerated()), id: \.element.id) { index, message in
                        if startsNewDay(at: index) {
                            ChatDayChip(date: message.sentAt)
                        }
                        MessageBubble(
                            message: message,
                            isMine: message.senderId == myId,
                            showSenderName: showsSenderName(at: index),
                            showStatus: index == lastMineIndex && store.uploadingImage == nil,
                            onPhotoTap: { viewingPhoto = message }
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
            .onChange(of: store.messages.last?.id) { _, lastId in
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

    private func startsNewDay(at index: Int) -> Bool {
        guard index > 0 else { return true }
        return !Calendar.current.isDate(store.messages[index - 1].sentAt,
                                        inSameDayAs: store.messages[index].sentAt)
    }

    /// In groups, show the sender's name above the first of their messages in a row.
    private func showsSenderName(at index: Int) -> Bool {
        let message = store.messages[index]
        guard conversation.isGroup, message.senderId != myId else { return false }
        guard index > 0 else { return true }
        return store.messages[index - 1].senderId != message.senderId || startsNewDay(at: index)
    }

    // MARK: - Input bar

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
                    .frame(width: 38, height: 38)
                    .background(Color(UIColor.secondarySystemGroupedBackground), in: Circle())
                    .overlay(Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 1))
            }
            .disabled(store.uploadingImage != nil)
            .accessibilityLabel("Add a photo")

            TextField("Message…", text: $draft, axis: .vertical)
                .font(.subheadline)
                .lineLimit(1...5)
                .focused($isInputFocused)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(UIColor.secondarySystemGroupedBackground), in: Capsule())
                .overlay(Capsule().stroke(Color.secondary.opacity(0.2), lineWidth: 1))

            Button(action: send) {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 38, height: 38)
                    .background(canSend ? Color.phBrand : Color.phBrand.opacity(0.4), in: Circle())
            }
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color.phBackground)
    }

    // MARK: - Actions

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, let user = session.currentUser, let uid = user.id else { return }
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
