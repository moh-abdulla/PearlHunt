import SwiftUI

// Buttons other features drop into their screens to open F6.
// They only need a `ChatActivity` — after merging with main, make one with
// `ChatActivity(listing: listing)` (AddAfterMerge/ChatActivity+Listing.swift).

/// "Message provider" — for the activity detail screen (F1, Jassim/F2).
/// Must be inside a NavigationStack; it pushes the provider chat.
///
///     MessageProviderButton(activity: ChatActivity(listing: listing))
struct MessageProviderButton: View {
    @Environment(SessionStore.self) private var session
    let activity: ChatActivity

    @State private var chat: Conversation?
    @State private var isOpening = false
    @State private var errorMessage: String?

    private var isOwnActivity: Bool { session.currentUser?.id == activity.providerId }

    var body: some View {
        Button(action: open) {
            Group {
                if isOpening {
                    ProgressView()
                } else {
                    Label("Message provider", systemImage: "bubble.left.and.bubble.right")
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Color.phBrand)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.phBrand, lineWidth: 1))
        }
        .disabled(isOpening || isOwnActivity)
        .opacity(isOwnActivity ? 0.4 : 1)
        .navigationDestination(item: $chat) { conversation in
            ChatView(conversation: conversation)
        }
        .alert("Couldn't open chat", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func open() {
        guard let user = session.currentUser, let uid = user.id else { return }
        isOpening = true
        Task {
            do {
                chat = try await ChatService().openProviderChat(activity: activity, explorerId: uid,
                                                                explorerName: user.fullName)
            } catch {
                errorMessage = error.localizedDescription
            }
            isOpening = false
        }
    }
}

/// "Share" — opens "Send to…" for an activity (activity detail screen, saved activities…).
///
///     ShareActivityButton(activity: ChatActivity(listing: listing))
struct ShareActivityButton: View {
    let activity: ChatActivity
    @State private var showSheet = false

    var body: some View {
        Button {
            showSheet = true
        } label: {
            Image(systemName: "paperplane")
        }
        .accessibilityLabel("Send to a chat")
        .sheet(isPresented: $showSheet) {
            ShareActivitySheet(activity: activity)
        }
    }
}


/// "Message" — opens a 1-to-1 chat with a specific person, e.g. an attendee on the
/// provider's attendees page (F2 · Jassim) or a profile. Must be inside a NavigationStack.
///
///     MessagePersonButton(userId: attendee.userId, name: attendee.name)
struct MessagePersonButton: View {
    @Environment(SessionStore.self) private var session
    let userId: String
    let name: String
    var photoURL: String? = nil
    var title = "Message"

    @State private var chat: Conversation?
    @State private var isOpening = false
    @State private var errorMessage: String?

    var body: some View {
        Button(action: open) {
            Group {
                if isOpening {
                    ProgressView()
                } else {
                    Label(title, systemImage: "bubble.left")
                }
            }
            .frame(minWidth: 44, minHeight: 44)
        }
        .disabled(isOpening || session.currentUser?.id == userId)
        .accessibilityLabel("Message \(name)")
        .navigationDestination(item: $chat) { conversation in
            ChatView(conversation: conversation)
        }
        .alert("Couldn't open chat", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func open() {
        guard let user = session.currentUser, let uid = user.id else { return }
        isOpening = true
        Task {
            do {
                chat = try await ChatService().openDirectChat(
                    myId: uid, myName: user.fullName,
                    with: ChatContact(id: userId, name: name, photoURL: photoURL))
            } catch {
                errorMessage = error.localizedDescription
            }
            isOpening = false
        }
    }
}
