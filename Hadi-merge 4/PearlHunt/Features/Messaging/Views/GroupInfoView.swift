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
    @State private var showAddMembers = false
    @State private var memberToRemove: String?
    @State private var profileTarget: ProfileTarget?

    private var conversation: Conversation { store.conversation }
    private var myId: String { session.currentUser?.id ?? "" }
    private var groupName: String { conversation.title(me: myId) }
    private var isEvent: Bool { conversation.isEvent }
    /// Event chats: only the host renames or adds people (attendees join through the event).
    private var canEditGroup: Bool { !isEvent || iAmCreator }
    /// Only the person who made the group can remove others.
    private var iAmCreator: Bool { conversation.createdBy == myId }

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
                    if isEvent {
                        Text("Event chat · \(members.count) going")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        Button("Rename") {
                            newName = groupName
                            showRename = true
                        }
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(Color.phBrand)
                    }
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
                        if canEditGroup {
                        Divider().padding(.leading, 58)
                        Button {
                            showAddMembers = true
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "plus")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color.phBrand)
                                    .frame(width: 32, height: 32)
                                    .background(Color.phBrand.opacity(0.1), in: Circle())
                                Text("Add members")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.phBrand)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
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
                            Text(isEvent ? "Leave event chat" : "Leave group")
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
        .navigationTitle(isEvent ? "Event info" : "Group info")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Leave \"\(groupName)\"?", isPresented: $showLeaveConfirm) {
            Button(isEvent ? "Leave event chat" : "Leave group", role: .destructive) { leave() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll stop receiving messages from this group. You can be added back later.")
        }
        .sheet(item: $profileTarget) { target in
            UserProfileSheet(userId: target.id, fallbackName: target.name)
        }
        .sheet(isPresented: $showAddMembers) {
            AddMembersView(existingMemberIds: conversation.memberIds) { newMembers in
                await store.addMembers(newMembers)
            }
        }
        .alert(
            "Remove \(memberToRemove.flatMap { conversation.memberNames[$0] } ?? "member")?",
            isPresented: Binding(get: { memberToRemove != nil }, set: { if !$0 { memberToRemove = nil } })
        ) {
            Button("Remove", role: .destructive) {
                if let uid = memberToRemove {
                    Task { await store.removeMember(uid) }
                }
                memberToRemove = nil
            }
            Button("Cancel", role: .cancel) { memberToRemove = nil }
        } message: {
            Text("They'll stop receiving messages from this group. You can add them back later.")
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
            // Tap a member to see their profile.
            Button {
                if uid != myId { profileTarget = ProfileTarget(id: uid, name: name) }
            } label: {
                HStack(spacing: 12) {
                    ChatAvatar(name: name, seed: uid, size: 32)
                    Text(uid == myId ? "You" : name)
                        .font(.subheadline)
                        .foregroundStyle(Color.primary)
                    Spacer()
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(uid == myId)
            .accessibilityHint(uid == myId ? "" : "Shows their profile")
            if iAmCreator && uid != myId {
                Button {
                    memberToRemove = uid
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove \(name)")
            }
            if uid == conversation.createdBy {
                Text(isEvent ? "Host" : "Creator")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color(UIColor.systemBackground))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary, in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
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
