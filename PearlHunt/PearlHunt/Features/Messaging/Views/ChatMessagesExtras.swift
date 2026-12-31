import SwiftUI

// F6 · In-App Messaging — Hadi Abbas
// Extra screens for message actions: Forward, Message info, Who reacted, Starred messages,
// and the pinned-message banner at the top of a chat.

// MARK: - Pinned message banner

/// "📌 Pinned message" at the top of a chat. Tap it to jump to the message.
struct PinnedMessageBanner: View {
    let pinned: ChatAnnouncement
    var onTap: () -> Void
    var onUnpin: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "pin.fill")
                .font(.footnote)
                .foregroundStyle(Color.phBrand)
                .accessibilityHidden(true)
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Pinned message")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.phBrand)
                    Text(pinned.text)
                        .font(.footnote)
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pinned message: \(pinned.text)")
            .accessibilityHint("Shows the message")

            Button(action: onUnpin) {
                Image(systemName: "xmark")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Unpin message")
        }
        .padding(.leading, 12)
        .background(Color(UIColor.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .stroke(Color.secondary.opacity(0.2), lineWidth: 1))
    }
}

// MARK: - Unread line

/// "Unread messages" line above the first message you hadn't read.
struct UnreadMessagesDivider: View {
    var body: some View {
        HStack(spacing: 8) {
            Rectangle().fill(Color.phBrand.opacity(0.35)).frame(height: 1)
            Text("Unread messages")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(Color.phBrand)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Color.phBrandTint, in: Capsule())
            Rectangle().fill(Color.phBrand.opacity(0.35)).frame(height: 1)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Forward

/// Pick one or more chats to forward a message to.
struct ForwardMessageSheet: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    let message: ChatMessage
    let currentChatId: String
    let onForward: ([Conversation]) async -> Void

    @State private var store = ConversationsStore()
    @State private var search = ""
    @State private var selected: Set<String> = []
    @State private var isSending = false

    private var myId: String { session.currentUser?.id ?? "" }

    private var chats: [Conversation] {
        let blocked = BlockList.shared.blockedIds
        let available = store.conversations.filter { chat in
            guard chat.id != currentChatId else { return false }
            guard !chat.isGroup, let other = chat.otherMemberId(me: myId) else { return true }
            return !blocked.contains(other)
        }
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return available }
        return available.filter { $0.title(me: myId).localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    // What's being forwarded
                    HStack(spacing: 10) {
                        Image(systemName: "arrowshape.turn.up.right.fill")
                            .foregroundStyle(Color.phBrand)
                        Text(message.previewText)
                            .font(.subheadline)
                            .lineLimit(2)
                        Spacer()
                    }
                    .padding(12)
                    .background(Color(UIColor.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))

                    ChatSearchField(placeholder: "Search chats", text: $search)

                    if chats.isEmpty {
                        Text(store.isLoading ? "Loading chats…" : "No other chats yet.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 20)
                    } else {
                        ChatCard {
                            ForEach(Array(chats.enumerated()), id: \.element.id) { index, chat in
                                if index > 0 { Divider().padding(.leading, 62) }
                                row(chat)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.phBackground.ignoresSafeArea())
            .navigationTitle("Forward to…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(selected.isEmpty ? "Send" : "Send (\(selected.count))") {
                        Task {
                            isSending = true
                            await onForward(store.conversations.filter { selected.contains($0.id) })
                            isSending = false
                            dismiss()
                        }
                    }
                    .disabled(selected.isEmpty || isSending)
                }
            }
            .task(id: myId) {
                if !myId.isEmpty {
                    store.start(uid: myId)
                    BlockList.shared.start(uid: myId)
                }
            }
            .onDisappear { store.stop() }
        }
    }

    private func row(_ chat: Conversation) -> some View {
        let isSelected = selected.contains(chat.id)
        return Button {
            if isSelected { selected.remove(chat.id) } else { selected.insert(chat.id) }
        } label: {
            HStack(spacing: 12) {
                ChatAvatar(name: chat.title(me: myId), seed: chat.avatarSeed(me: myId),
                           isGroup: chat.isGroup,
                           photoURL: chat.isGroup ? chat.photoURL : nil, size: 38)
                Text(chat.title(me: myId))
                    .font(.subheadline)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                Spacer()
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.phBrand : Color.secondary.opacity(0.5))
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Message info

/// For my own messages: who has read it, and who it was delivered to.
struct MessageInfoSheet: View {
    @Environment(\.dismiss) private var dismiss
    let message: ChatMessage
    let conversation: Conversation
    let myId: String

    private var others: [String] { conversation.memberIds.filter { $0 != myId } }
    private var readers: [String] { conversation.readers(of: message, me: myId) }
    private var notYet: [String] { others.filter { !readers.contains($0) } }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(message.previewText)
                            .font(.subheadline)
                            .lineLimit(4)
                        Text("Sent \(message.sentAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 2)
                }
                Section("Read by") {
                    if readers.isEmpty {
                        Text("No one yet").foregroundStyle(.secondary)
                    }
                    ForEach(readers, id: \.self) { uid in
                        personRow(uid, time: conversation.readAt?[uid])
                    }
                }
                Section("Delivered to") {
                    if notYet.isEmpty {
                        Text("Everyone has read it").foregroundStyle(.secondary)
                    }
                    ForEach(notYet, id: \.self) { uid in
                        personRow(uid, time: nil)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Message info")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func personRow(_ uid: String, time: Date?) -> some View {
        let name = conversation.memberNames[uid] ?? "Member"
        return HStack(spacing: 12) {
            ChatAvatar(name: name, seed: uid, size: 32)
            Text(name).font(.subheadline)
            Spacer()
            if let time {
                Text(ChatTime.timeLabel(time))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Who reacted

struct ReactionsSheet: View {
    @Environment(\.dismiss) private var dismiss
    let message: ChatMessage
    let memberNames: [String: String]
    let myId: String
    /// Tapping your own reaction removes it.
    let onRemoveMine: () -> Void

    var body: some View {
        NavigationStack {
            List {
                ForEach((message.reactions ?? [:]).sorted { $0.value < $1.value }, id: \.key) { uid, emoji in
                    Button {
                        guard uid == myId else { return }
                        onRemoveMine()
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            ChatAvatar(name: memberNames[uid] ?? "Member", seed: uid, size: 32)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(uid == myId ? "You" : (memberNames[uid] ?? "Member"))
                                    .font(.subheadline)
                                    .foregroundStyle(Color.primary)
                                if uid == myId {
                                    Text("Tap to remove")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            Text(emoji).font(.title3)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Reactions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Starred messages

/// The messages you starred in this chat. Tap one to jump to it.
struct StarredMessagesSheet: View {
    @Environment(\.dismiss) private var dismiss
    let messages: [ChatMessage]
    let myId: String
    let onSelect: (ChatMessage) -> Void
    let onUnstar: (ChatMessage) -> Void

    var body: some View {
        NavigationStack {
            Group {
                if messages.isEmpty {
                    ContentUnavailableView(
                        "No starred messages",
                        systemImage: "star",
                        description: Text("Touch and hold a message and tap Star to save it here.")
                    )
                } else {
                    List {
                        ForEach(messages) { message in
                            Button {
                                onSelect(message)
                                dismiss()
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack {
                                        Text(message.senderId == myId ? "You" : message.senderName)
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(Color.phBrand)
                                        Spacer()
                                        Text(ChatTime.dayLabel(message.sentAt))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(message.previewText)
                                        .font(.subheadline)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(3)
                                }
                                .padding(.vertical, 2)
                            }
                            .buttonStyle(.plain)
                            .swipeActions {
                                Button("Unstar", systemImage: "star.slash") { onUnstar(message) }
                                    .tint(.orange)
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color("AppBackground").ignoresSafeArea())
                }
            }
            .navigationTitle("Starred messages")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
