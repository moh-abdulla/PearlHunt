import SwiftUI

/// Prototype: GroupInfo_Hadi_202402220 + LeaveGroupDialog_Hadi_202402220
/// Opened by tapping the group's name at the top of a chat.
/// Shows the members (live), rename, mute, and leave.
struct GroupInfoView: View {
    @Environment(SessionStore.self) private var session

    let store: ChatStore
    /// Called after the user has left — the chat screen then closes itself.
    let onLeft: () -> Void

    @State private var showLeaveConfirm = false
    @State private var showRename = false
    @State private var newName = ""
    @State private var isLeaving = false

    private var conversation: Conversation { store.conversation }
    private var myId: String { session.currentUser?.id ?? "" }
    private var groupName: String { conversation.name ?? "Group" }

    /// Me first, then everyone else A–Z.
    private var members: [String] {
        conversation.memberIds.sorted { a, b in
            if a == myId { return true }
            if b == myId { return false }
            let nameA = conversation.memberNames[a] ?? ""
            let nameB = conversation.memberNames[b] ?? ""
            return nameA.localizedCaseInsensitiveCompare(nameB) == .orderedAscending
        }
    }

    private var isMutedBinding: Binding<Bool> {
        Binding(
            get: { conversation.isMuted(for: myId) },
            set: { newValue in Task { await store.setMuted(newValue, uid: myId) } }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Group header
                VStack(spacing: 6) {
                    ChatAvatar(name: groupName, seed: conversation.id, isGroup: true, size: 72)
                    Text(groupName)
                        .font(.title3.weight(.bold))
                        .multilineTextAlignment(.center)
                    Button("Rename") {
                        newName = groupName
                        showRename = true
                    }
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Color.phBrand)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)

                // Members
                VStack(alignment: .leading, spacing: 8) {
                    ChatSectionHeader(title: "Members · \(members.count)")
                    ChatCard {
                        ForEach(Array(members.enumerated()), id: \.element) { index, uid in
                            if index > 0 { Divider().padding(.leading, 58) }
                            memberRow(uid)
                        }
                    }
                }

                // Mute
                ChatCard {
                    Toggle(isOn: isMutedBinding) {
                        Label("Mute notifications", systemImage: "bell.slash")
                            .font(.subheadline)
                    }
                    .tint(Color.phBrand)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }

                // Leave
                Button {
                    showLeaveConfirm = true
                } label: {
                    Group {
                        if isLeaving {
                            ProgressView()
                        } else {
                            Text("Leave group")
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Color(UIColor.secondarySystemGroupedBackground),
                                in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.8), lineWidth: 1))
                }
                .disabled(isLeaving)
            }
            .padding(16)
        }
        .background(Color.phBackground.ignoresSafeArea())
        .navigationTitle("Group info")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Leave \"\(groupName)\"?", isPresented: $showLeaveConfirm) {
            Button("Leave group", role: .destructive) { leave() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll stop receiving messages from this group. You can be added back later.")
        }
        .alert("Rename group", isPresented: $showRename) {
            TextField("Group name", text: $newName)
            Button("Save") {
                let name = newName
                Task { await store.rename(to: name) }
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func memberRow(_ uid: String) -> some View {
        let name = conversation.memberNames[uid] ?? "PearlHunt user"
        return HStack(spacing: 12) {
            ChatAvatar(name: name, seed: uid, size: 32)
            Text(uid == myId ? "You" : name)
                .font(.subheadline)
            Spacer()
            if uid == conversation.createdBy {
                Text("Creator")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color(UIColor.systemBackground))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary, in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
    }

    private func leave() {
        isLeaving = true
        Task {
            let left = await store.leaveGroup(uid: myId)
            isLeaving = false
            if left { onLeft() }
        }
    }
}
