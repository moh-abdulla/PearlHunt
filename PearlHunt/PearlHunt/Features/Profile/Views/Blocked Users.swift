import SwiftUI

/// F5 · Profile Settings → Blocked Users — Hadi Abbas
/// Shows the real block list (users/{uid}.blockedUserIds), shared with Messaging (F6).
/// Blocking happens from a chat (long-press → Block sender, or when reporting a message).
struct BlockedUsersView: View {
    @Environment(SessionStore.self) private var session

    @State private var people: [ChatContact] = []
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var toast: String?

    private let blockService = BlockService()
    private var blockList: BlockList { BlockList.shared }

    var body: some View {
        Form {
            if isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity)
            } else if blockList.blockedIds.isEmpty {
                Text("You haven't blocked anyone yet.")
                    .foregroundColor(.secondary)
            } else {
                Section {
                    ForEach(people.filter { blockList.isBlocked($0.id) }) { person in
                        HStack(spacing: 12) {
                            ChatAvatar(name: person.name, seed: person.id, photoURL: person.photoURL, size: 36)
                            Text(person.name)
                                .lineLimit(1)
                            Spacer()
                            Button("Unblock") { unblock(person) }
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(Color.phInk)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 44)
                                .overlay(Capsule().strokeBorder(Color.phLine))
                                .frame(minHeight: 44)
                                .buttonStyle(.borderless)
                        }
                    }
                } footer: {
                    Text("Blocked people can't message you, their chat is hidden from Messages, and you won't see their messages in group chats. Unblock someone to see your chat with them again.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Blocked Users")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: blockList.blockedIds) { await load() }
        .overlay(alignment: .bottom) {
            if let toast {
                ProfileToast(text: toast).padding(.bottom, 24)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: toast)
        .alert("Something went wrong", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func load() async {
        if let uid = session.currentUser?.id {
            blockList.start(uid: uid)
        }
        let ids = Array(blockList.blockedIds)
        // Only look up names we don't have yet.
        let missing = ids.filter { id in !people.contains { $0.id == id } }
        if !missing.isEmpty {
            people += await blockService.contacts(for: missing, me: session.currentUser?.id)
            people.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        isLoading = false
    }

    private func unblock(_ person: ChatContact) {
        Task {
            do {
                try await blockList.unblock(person.id)
                // Prototype: UserUnblocked — confirm it worked.
                toast = "\(person.name) unblocked. Your chat with them is back in Messages."
                try? await Task.sleep(for: .seconds(3))
                toast = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }
}
