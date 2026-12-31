import SwiftUI
import FirebaseFirestore

/// A person's profile, opened by tapping them in Messaging:
/// the chat header (1-to-1 and provider chats), a sender's name in a group, or a member in Group info.
/// Shows their photo, name, role, bio and hobbies, with Message, Mute chat, Block / Unblock and Report.
/// "Mute chat" works like WhatsApp: 8 hours, 1 day, 1 week or Always (or Unmute).
///
/// "Add friend" belongs to F8 (Ali Khamis). When friends exist, pass a `friendButton`:
///     UserProfileSheet(userId: id, fallbackName: name) { userId in AnyView(AddFriendButton(userId: userId)) }
struct UserProfileSheet: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    let userId: String
    let fallbackName: String
    /// Show "Message" (hide it when the sheet is opened from your 1-to-1 chat with this person).
    var showsMessageButton = true
    /// Called with the chat to open when the user taps "Message".
    var onOpenChat: ((Conversation) -> Void)? = nil
    /// The chat this sheet was opened from (so "Mute chat" mutes that chat). If nil, the sheet
    /// looks for your 1-to-1 chat with this person instead.
    var chatStore: ChatStore? = nil
    /// Slot for F8's friend-request button.
    var friendButton: ((String) -> AnyView)? = nil

    @State private var user: AppUser?
    @State private var isLoading = true
    @State private var showBlockConfirm = false
    @State private var showReport = false
    @State private var showOtherReason = false
    @State private var otherReason = ""
    @State private var isOpeningChat = false
    @State private var toast: String?
    @State private var errorMessage: String?
    /// Your 1-to-1 chat with this person, if the sheet wasn't given one (used by "Mute chat").
    @State private var foundChat: Conversation?
    @State private var muteBusy = false
    @State private var showFullProfile = false

    private var myId: String { session.currentUser?.id ?? "" }
    private var isMe: Bool { userId == myId }
    private var name: String { user?.fullName ?? fallbackName }
    private var isBlocked: Bool { BlockList.shared.isBlocked(userId) }
    /// The chat "Mute chat" applies to (live when it comes from the open chat).
    private var muteChat: Conversation? { chatStore?.conversation ?? foundChat }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PHSpacing.m) {
                    header
                    if isLoading {
                        ProgressView().padding(.top, PHSpacing.l)
                    } else {
                        if let bio = user?.bio, !bio.isEmpty {
                            section("About") {
                                Text(bio).font(.phBody).foregroundStyle(Color.phInk)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        if let hobbies = user?.hobbies, !hobbies.isEmpty {
                            section("Hobbies") {
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 90), spacing: 8)], alignment: .leading, spacing: 8) {
                                    ForEach(hobbies, id: \.self) { hobby in
                                        Text(hobby)
                                            .font(.phFootnote)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(Color.phSand, in: Capsule())
                                    }
                                }
                            }
                        }
                        if !isMe { actions }
                    }
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .overlay(alignment: .bottom) {
                if let toast { ProfileToast(text: toast).padding(.bottom, 16) }
            }
            .animation(.easeInOut(duration: 0.25), value: toast)
            .task { await load() }
            .alert("Block \(name)?", isPresented: $showBlockConfirm) {
                Button("Block", role: .destructive) { Task { await setBlocked(true) } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("They won't be able to message you, and you won't see their messages in groups. You can unblock them in Settings → Blocked users.")
            }
            .confirmationDialog("Report \(name)", isPresented: $showReport, titleVisibility: .visible) {
                ForEach(MessageReportReason.allCases) { reason in
                    Button(reason.rawValue) {
                        if reason == .other {
                            // "Something else" → ask for the reason first.
                            otherReason = ""
                            showOtherReason = true
                        } else {
                            Task { await report(reason) }
                        }
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your report is anonymous. Admins will review this profile.")
            }
            .alert("What's wrong?", isPresented: $showOtherReason) {
                TextField("Describe the problem", text: $otherReason)
                Button("Send report") {
                    let text = otherReason.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !text.isEmpty else { return }   // a reason is required for "Something else"
                    Task { await report(.other, details: text) }
                }
                .disabled(otherReason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Tell the admins why you're reporting \(name).")
            }
            .alert("Something went wrong", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        .presentationDetents([.medium, .large])
        // Full page, like the prototype (its own ‹ back button closes it).
        .fullScreenCover(isPresented: $showFullProfile) {
            PublicProfileView(userId: userId, fallbackName: name)
        }
    }

    private var header: some View {
        VStack(spacing: PHSpacing.xs) {
            ChatAvatar(name: name, seed: userId, photoURL: user?.photoURL, size: 88)
            Text(isMe ? "\(name) (you)" : name)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
                .accessibilityAddTraits(.isHeader)
            // "View profile" → their full profile page: badges, counts and public Hobby Log.
            Button {
                showFullProfile = true
            } label: {
                Text("View profile")
                    .font(.phCallout)
                    .foregroundStyle(Color.phBrand)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 32)
                    .background(Color.phBrandTint, in: Capsule())
                    .frame(minHeight: 44)          // easy to tap
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows \(name)'s badges and friends")
            HStack(spacing: 6) {
                if let role = user?.role {
                    Text(role.displayName)
                        .font(.phCaption)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.phBrandTint, in: Capsule())
                        .foregroundStyle(Color.phBrand)
                }
                if let since = user?.createdAt {
                    Text("Member since \(since.formatted(.dateTime.month(.abbreviated).year()))")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk3)
                }
            }
            if isBlocked {
                Label("Blocked", systemImage: "nosign")
                    .font(.phCaption)
                    .foregroundStyle(Color.phBrand)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var actions: some View {
        VStack(spacing: PHSpacing.xs) {
            if let friendButton {
                friendButton(userId)
            }
            if showsMessageButton && onOpenChat != nil && !isBlocked {
                PHButton("Message", systemImage: "bubble.left", isLoading: isOpeningChat) {
                    Task { await openChat() }
                }
            }
            if let chat = muteChat {
                muteMenu(for: chat)
            }
            if isBlocked {
                PHButton("Unblock", kind: .secondary, systemImage: "nosign") {
                    Task { await setBlocked(false) }
                }
            } else {
                PHButton("Block", kind: .secondary, systemImage: "nosign") { showBlockConfirm = true }
            }
            PHButton("Report", kind: .ghost, systemImage: "flag") { showReport = true }
        }
        .padding(.top, PHSpacing.s)
    }

    /// "Mute chat" → 8 hours / 1 day / 1 week / Always, or Unmute. Looks like the other buttons.
    private func muteMenu(for chat: Conversation) -> some View {
        let isMuted = chat.isMuted(for: myId)
        return Menu {
            if isMuted {
                Button {
                    Task { await setChatMute(nil, chat: chat) }
                } label: {
                    Label("Unmute", systemImage: "bell")
                }
            }
            Section("Mute for") {
                ForEach(ChatMuteDuration.allCases) { duration in
                    Button(duration.rawValue) {
                        Task { await setChatMute(duration, chat: chat) }
                    }
                }
            }
        } label: {
            ZStack {
                VStack(spacing: 2) {
                    HStack(spacing: PHSpacing.xs) {
                        Image(systemName: isMuted ? "bell.slash.fill" : "bell.slash")
                        Text(isMuted ? "Muted" : "Mute chat")
                    }
                    .font(.phButton)
                    if let description = chat.muteDescription(for: myId), description != "Muted" {
                        Text(description)            // e.g. "Muted until 9:30 PM"
                            .font(.phCaption)
                            .foregroundStyle(Color.phInk2)
                    }
                }
                .opacity(muteBusy ? 0 : 1)
                if muteBusy { ProgressView().tint(.phInk) }
            }
            .foregroundStyle(Color.phInk)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
            .overlay {
                RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .strokeBorder(Color.phInk, lineWidth: 1.5)
            }
        }
        .disabled(muteBusy)
        .accessibilityLabel(chat.muteDescription(for: myId) ?? "Mute chat")
        .accessibilityHint("Choose how long to mute this chat")
    }

    private func setChatMute(_ duration: ChatMuteDuration?, chat: Conversation) async {
        guard !myId.isEmpty, !muteBusy else { return }
        muteBusy = true
        defer { muteBusy = false }
        do {
            try await ChatService().setMute(duration, conversationId: chat.id, uid: myId)
            switch duration {
            case .none: showToast("Chat unmuted.")
            case .some(.always): showToast("Chat muted.")
            case .some(let timed): showToast("Chat muted for \(timed.rawValue).")
            }
            // The open chat updates by itself; a chat we looked up needs reading again.
            if chatStore == nil { foundChat = await directChat() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Your 1-to-1 (or provider) chat with this person, if you have one.
    private func directChat() async -> Conversation? {
        guard !myId.isEmpty, !isMe else { return nil }
        let snapshot = try? await Firestore.firestore().collection(ChatCollections.conversations)
            .whereField("memberIds", arrayContains: myId)
            .getDocuments()
        for document in snapshot?.documents ?? [] {
            guard var chat = try? document.data(as: Conversation.self) else { continue }
            chat.id = document.documentID
            if !chat.isGroup && chat.memberIds.contains(userId) { return chat }
        }
        return nil
    }

    private func section<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            Text(title).phOverline()
            content()
        }
        .padding(PHSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
    }

    private func load() async {
        if !myId.isEmpty { BlockList.shared.start(uid: myId) }
        user = try? await UserService().fetchUser(uid: userId)
        if chatStore == nil { foundChat = await directChat() }
        isLoading = false
    }

    private func setBlocked(_ blocked: Bool) async {
        do {
            if blocked {
                try await BlockList.shared.block(userId)
                showToast("\(name) is blocked.")
            } else {
                try await BlockList.shared.unblock(userId)
                showToast("\(name) unblocked.")
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func report(_ reason: MessageReportReason, details: String? = nil) async {
        do {
            try await ChatService().reportUser(userId: userId, userName: name, reason: reason,
                                               details: details, reporterId: myId)
            showToast("Thanks — our team will review this profile.")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func openChat() async {
        guard let me = session.currentUser, let uid = me.id else { return }
        isOpeningChat = true
        defer { isOpeningChat = false }
        do {
            let chat = try await ChatService().openDirectChat(
                myId: uid, myName: me.fullName,
                with: ChatContact(id: userId, name: name, photoURL: user?.photoURL))
            onOpenChat?(chat)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if toast == text { toast = nil }
        }
    }
}

/// Lets `.sheet(item:)` open a profile for a uid.
struct ProfileTarget: Identifiable, Hashable {
    let id: String      // uid
    let name: String
}
