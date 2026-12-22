import SwiftUI

/// Prototype: SendTo_Hadi_202402220
/// "Send to…" — share an activity card into any of your chats.
struct ShareActivitySheet: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    let activity: ChatActivity

    @State private var store = ConversationsStore()
    @State private var search = ""
    @State private var sentIds: Set<String> = []
    @State private var sendingId: String?
    @State private var errorMessage: String?

    private let service = ChatService()
    private var myId: String { session.currentUser?.id ?? "" }

    private var chats: [Conversation] {
        let blocked = BlockList.shared.blockedIds
        let available = store.conversations.filter { chat in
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
                    // What's being shared
                    HStack(spacing: 12) {
                        ChatActivityImage(activity: activity)
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(activity.title).font(.subheadline.weight(.semibold))
                            Text(activity.detailLine).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    ChatSearchField(placeholder: "Search chats and friends", text: $search)

                    if store.isLoading && session.currentUser != nil {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 20)
                    } else if chats.isEmpty {
                        Text(store.conversations.isEmpty ? "You don't have any chats yet." : "No chats match \"\(search)\".")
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
            .navigationTitle("Send to…")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: session.currentUser?.id) {
                if let uid = session.currentUser?.id {
                    store.start(uid: uid)
                    BlockList.shared.start(uid: uid)
                }
            }
            .onDisappear { store.stop() }
            .alert("Couldn't send", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func row(_ chat: Conversation) -> some View {
        let sent = sentIds.contains(chat.id)
        return HStack(spacing: 12) {
            ChatAvatar(name: chat.title(me: myId), seed: chat.avatarSeed(me: myId),
                       isGroup: chat.isGroup, size: 36)
            Text(chat.title(me: myId))
                .font(.subheadline)
                .lineLimit(1)
            Spacer()
            Button {
                send(to: chat)
            } label: {
                Group {
                    if sendingId == chat.id {
                        ProgressView().tint(.white)
                    } else {
                        Text(sent ? "Sent" : "Send")
                    }
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(sent ? Color.secondary : Color.white)
                .frame(minWidth: 56)
                .padding(.vertical, 7)
                .background(sent ? Color.secondary.opacity(0.15) : Color.phBrand,
                            in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .disabled(sent || sendingId != nil)
            .accessibilityLabel(sent ? "Sent to \(chat.title(me: myId))" : "Send to \(chat.title(me: myId))")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func send(to chat: Conversation) {
        guard let user = session.currentUser, let uid = user.id else { return }
        sendingId = chat.id
        Task {
            do {
                try await service.sendActivity(activity, in: chat, senderId: uid, senderName: user.fullName)
                sentIds.insert(chat.id)
            } catch {
                errorMessage = error.localizedDescription
            }
            sendingId = nil
        }
    }
}
