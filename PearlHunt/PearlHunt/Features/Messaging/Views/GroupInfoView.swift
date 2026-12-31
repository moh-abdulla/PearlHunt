import SwiftUI
import PhotosUI

/// Prototype: GroupInfo_Hadi_202402220 + LeaveGroupDialog_Hadi_202402220
/// Opened by tapping the group's name at the top of a chat.
/// Shows the members (live), group photo, rename, admins, group settings, mute, and leave.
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
    @State private var photoItem: PhotosPickerItem?
    @State private var showPhotoPicker = false
    @State private var isUploadingPhoto = false

    private var conversation: Conversation { store.conversation }
    private var myId: String { session.currentUser?.id ?? "" }
    private var groupName: String { conversation.title(me: myId) }
    private var isEvent: Bool { conversation.isEvent }
    /// Name and photo (group settings can limit this to admins; event chats: only the host).
    private var canEditInfo: Bool { conversation.can(myId, .editInfo) }
    /// Adding people (group settings can limit this to admins; event chats: only the host).
    private var canAddMembers: Bool { conversation.can(myId, .addMembers) }
    private var iAmCreator: Bool { conversation.createdBy == myId }
    /// Admins (and the creator) can remove people and make others admin.
    private var iAmAdmin: Bool { conversation.isAdmin(myId) }

    /// Admins can remove anyone except the creator.
    private func canRemove(_ uid: String) -> Bool {
        iAmAdmin && uid != myId && uid != conversation.createdBy
    }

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


    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Group header
                VStack(spacing: 6) {
                    groupPhoto
                    Text(groupName)
                        .font(.title3.weight(.bold))
                        .multilineTextAlignment(.center)
                    if isEvent {
                        Text("Event chat · \(members.count) going")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else if canEditInfo {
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
                                // Admins can remove someone by swiping their row left
                                // or by touching and holding it.
                                .modifier(SwipeToRemove(isEnabled: canRemove(uid)) {
                                    memberToRemove = uid
                                })
                                .contextMenu {
                                    if iAmAdmin && uid != myId && !isEvent && uid != conversation.createdBy {
                                        if conversation.isAdmin(uid) {
                                            Button("Dismiss as admin", systemImage: "person.badge.shield.checkmark") {
                                                Task { await store.setAdmin(false, uid: uid) }
                                            }
                                        } else {
                                            Button("Make group admin", systemImage: "person.badge.shield.checkmark.fill") {
                                                Task { await store.setAdmin(true, uid: uid) }
                                            }
                                        }
                                    }
                                    if canRemove(uid) {
                                        Button(role: .destructive) {
                                            memberToRemove = uid
                                        } label: {
                                            Label("Remove from group", systemImage: "person.badge.minus")
                                        }
                                    }
                                }
                        }
                        if canAddMembers {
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

                // Group settings (admins only; not for event chats)
                if iAmAdmin && !isEvent {
                    ChatCard {
                        NavigationLink {
                            GroupSettingsView(store: store)
                        } label: {
                            HStack {
                                Label("Group settings", systemImage: "gearshape")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.primary)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 4)
                    }
                }

                // Mute (like WhatsApp: 8 hours, 1 week or Always)
                ChatCard {
                    Menu {
                        if conversation.isMuted(for: myId) {
                            Button {
                                Task { await store.setMute(nil, uid: myId) }
                            } label: {
                                Label("Unmute", systemImage: "bell")
                            }
                        }
                        Section("Mute for") {
                            ForEach(ChatMuteDuration.allCases) { duration in
                                Button(duration.rawValue) {
                                    Task { await store.setMute(duration, uid: myId) }
                                }
                            }
                        }
                    } label: {
                        HStack {
                            Label("Mute notifications",
                                  systemImage: conversation.isMuted(for: myId) ? "bell.slash.fill" : "bell.slash")
                                .font(.subheadline)
                                .foregroundStyle(Color.primary)
                            Spacer()
                            Text(conversation.muteDescription(for: myId) ?? "Off")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 4)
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
        .overlay(alignment: .bottom) {
            if let toast = store.toastMessage {
                ChatToast(text: toast)
                    .padding(.bottom, 24)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: store.toastMessage)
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
        .photosPicker(isPresented: $showPhotoPicker, selection: $photoItem, matching: .images)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            photoItem = nil
            Task {
                isUploadingPhoto = true
                if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                    await store.setGroupPhoto(image)
                } else {
                    store.errorMessage = "Couldn't load that photo."
                }
                isUploadingPhoto = false
            }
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
            // Tap a member to see their profile. A tap (not a Button) cancels as soon as the finger
            // moves, so swiping the row to remove someone never opens their profile.
            HStack(spacing: 12) {
                ChatAvatar(name: name, seed: uid, size: 32)
                Text(uid == myId ? "You" : name)
                    .font(.subheadline)
                    .foregroundStyle(Color.primary)
                Spacer()
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .onTapGesture {
                if uid != myId { profileTarget = ProfileTarget(id: uid, name: name) }
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(uid == myId ? [] : .isButton)
            .accessibilityHint(uid == myId ? "" : "Shows their profile")
            .accessibilityAction {
                if uid != myId { profileTarget = ProfileTarget(id: uid, name: name) }
            }
            if uid == conversation.createdBy {
                Text(isEvent ? "Host" : "Creator")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color(UIColor.systemBackground))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.primary, in: Capsule())
            } else if conversation.isAdmin(uid) {
                Text("Admin")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.phBrand.opacity(0.1), in: Capsule())
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityElement(children: .contain)
        // VoiceOver: swipe up/down on the row and choose "Remove from group".
        .accessibilityActions {
            if iAmAdmin && uid != myId && !isEvent && uid != conversation.createdBy {
                Button(conversation.isAdmin(uid) ? "Dismiss as admin" : "Make group admin") {
                    Task { await store.setAdmin(!conversation.isAdmin(uid), uid: uid) }
                }
            }
            if canRemove(uid) {
                Button("Remove from group") { memberToRemove = uid }
            }
        }
    }

    /// Group photo: tap to change it (if you're allowed to edit group info).
    @ViewBuilder
    private var groupPhoto: some View {
        let avatar = ChatAvatar(name: groupName, seed: conversation.id, isGroup: true,
                                photoURL: conversation.photoURL, size: 72)
            .overlay {
                if isUploadingPhoto {
                    Circle().fill(.black.opacity(0.35))
                    ProgressView().tint(.white)
                }
            }
        if canEditInfo && !isEvent {
            Menu {
                Button(conversation.photoURL == nil ? "Add group photo" : "Change photo", systemImage: "photo") {
                    showPhotoPicker = true
                }
                if conversation.photoURL != nil {
                    Button("Remove photo", systemImage: "trash", role: .destructive) {
                        Task { await store.removeGroupPhoto() }
                    }
                }
            } label: {
                avatar
                    .overlay(alignment: .bottomTrailing) {
                        Image(systemName: "camera.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 26, height: 26)
                            .background(Color.phBrand, in: Circle())
                            .overlay(Circle().stroke(Color.phBackground, lineWidth: 2))
                    }
            }
            .disabled(isUploadingPhoto)
            .accessibilityLabel("Group photo")
            .accessibilityHint("Change the group photo")
        } else {
            avatar
        }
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

/// Swipe a member row to the left to show a red "Remove" button (like Mail and Messages).
/// A long swipe removes straight away (it still asks to confirm).
private struct SwipeToRemove: ViewModifier {
    let isEnabled: Bool
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragStart: CGFloat?
    private let buttonWidth: CGFloat = 88

    func body(content: Content) -> some View {
        if isEnabled {
            ZStack(alignment: .trailing) {
                Button {
                    close()
                    onRemove()
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: "person.badge.minus")
                        Text("Remove").font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(.white)
                    .frame(width: buttonWidth)
                    .frame(maxHeight: .infinity)
                    .background(Color.red)
                }
                .buttonStyle(.plain)
                .opacity(offset < 0 ? 1 : 0)
                .accessibilityHidden(true)

                content
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    // While the row is open, a tap on it just closes it.
                    .overlay {
                        if offset != 0 {
                            Color.clear
                                .contentShape(Rectangle())
                                .onTapGesture { close() }
                        }
                    }
                    .offset(x: offset)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 20)
                            .onChanged { value in
                                // Only sideways drags — up/down still scrolls the screen.
                                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                                if dragStart == nil { dragStart = offset }
                                let proposed = (dragStart ?? 0) + value.translation.width
                                offset = min(0, max(-buttonWidth * 2, proposed))
                            }
                            .onEnded { _ in
                                dragStart = nil
                                withAnimation(.snappy) {
                                    if offset < -buttonWidth * 1.6 {
                                        offset = 0
                                        onRemove()
                                    } else {
                                        offset = offset < -buttonWidth / 2 ? -buttonWidth : 0
                                    }
                                }
                            }
                    )
            }
            .clipped()
        } else {
            content
        }
    }

    private func close() {
        withAnimation(.snappy) { offset = 0 }
    }
}
