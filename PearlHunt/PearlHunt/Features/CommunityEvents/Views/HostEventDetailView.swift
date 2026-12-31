import SwiftUI

/// F10 · One of the host's events. Prototype: HostEventDetail_AliMohsin_202301252.
/// Who's going (message anyone), the event's group chat (F6), edit & resubmit, share, cancel.
/// "Send announcement" from the prototype was replaced by the event chat (final feature list).
struct HostEventDetailView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State var event: CommunityEvent
    var onChange: () -> Void = {}

    @State private var chat: Conversation?
    @State private var isOpeningChat = false
    @State private var showEdit = false
    @State private var confirmCancel = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    private var attendees: [(id: String, name: String)] {
        event.attendeeIds.map { ($0, event.attendeeNames[$0] ?? "PearlHunt member") }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                CommunityEventThumbnail(event: event, size: nil, height: 150)

                VStack(alignment: .leading, spacing: 6) {
                    Label(event.whenText, systemImage: "calendar")
                    Label(event.meetingPoint, systemImage: "mappin.and.ellipse")
                }
                .font(.phSubhead).foregroundStyle(Color.phInk2)

                if event.status != .verified {
                    statusNotice
                }

                HStack(spacing: PHSpacing.s) {
                    statBox("\(event.going)", "Going", tint: .phInk)
                    statBox("\(event.spotsLeft)", "Spots left", tint: .phInk)
                    statBox("Free", "Entry", tint: .phSuccess)
                }

                if !event.details.isEmpty {
                    Text(event.details).font(.phBody).foregroundStyle(Color.phInk)
                }

                Text("Attendees").font(.phTitle2).foregroundStyle(Color.phInk)
                if attendees.isEmpty {
                    Text(event.status == .verified ? "No one has joined yet. Share your event to get people coming."
                                                   : "People can join once the admin verifies your event.")
                        .font(.phSubhead).foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .phCard()
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(attendees.enumerated()), id: \.element.id) { index, person in
                            if index > 0 { Divider().overlay(Color.phLine) }
                            HStack(spacing: 12) {
                                ChatAvatar(name: person.name, seed: person.id, size: 38)
                                Text(person.name).font(.phHeadline).foregroundStyle(Color.phInk)
                                Spacer()
                                MessagePersonButton(userId: person.id, name: person.name)
                                    .labelStyle(.iconOnly)
                                    .foregroundStyle(Color.phInk2)
                            }
                            .padding(.horizontal, PHSpacing.m)
                            .padding(.vertical, 6)
                        }
                    }
                    .phCard(padding: 0)
                }

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(event.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    if !event.isPast {
                        Button("Edit event", systemImage: "pencil") { showEdit = true }
                    }
                    if event.status == .verified {
                        ShareLink(item: shareText) { Label("Share", systemImage: "square.and.arrow.up") }
                    }
                    Button("Cancel event", systemImage: "trash", role: .destructive) { confirmCancel = true }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .accessibilityLabel("Event options")
            }
        }
        .safeAreaInset(edge: .bottom) {
            if event.status == .verified {
                HStack(spacing: 12) {
                    PHButton("Event chat", systemImage: "bubble.left.and.bubble.right", isLoading: isOpeningChat) { openChat() }
                    ShareLink(item: shareText) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 18, weight: .semibold))
                            .frame(width: 52, height: 52)
                            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).stroke(Color.phLine))
                    }
                    .accessibilityLabel("Share event")
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.s)
                .background(Color.phBackground)
            }
        }
        .navigationDestination(item: $chat) { ChatView(conversation: $0) }
        .navigationDestination(isPresented: $showEdit) {
            CreateCommunityEventView(editing: event) {
                onChange()
                Task { await reload() }
            }
        }
        .confirmationDialog("Cancel “\(event.title)”?", isPresented: $confirmCancel, titleVisibility: .visible) {
            Button("Cancel event", role: .destructive) { cancelEvent() }
            Button("Keep event", role: .cancel) {}
        } message: {
            Text(event.going > 0 ? "The \(event.going) people who joined will be notified." : "This can't be undone.")
        }
        .refreshable { await reload() }
    }

    private var shareText: String {
        "Join me at “\(event.title)” on PearlHunt — \(event.whenText) at \(event.meetingPoint). It's free!"
    }

    private var statusNotice: some View {
        let text: String = switch event.status {
        case .pending: "Waiting for an admin to check your event. It isn't public yet."
        case .changesRequested: "The admin asked for changes. Edit your event and it goes back for checking."
        case .rejected: "This event wasn't approved."
        case .verified: ""
        }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                CommunityEventStatusPill(event: event)
                Spacer()
            }
            Text(text).font(.phSubhead).foregroundStyle(Color.phInk)
            if !event.adminNote.isEmpty {
                Text("Admin's note: \(event.adminNote)").font(.phSubhead).foregroundStyle(Color.phInk2)
            }
            if event.status == .changesRequested || event.status == .rejected {
                Button("Edit & resubmit") { showEdit = true }
                    .font(.phSubhead.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PHSpacing.m)
        .background(Color.phWarningTint.opacity(0.6), in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
    }

    private func statBox(_ value: String, _ label: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.phTitle1).foregroundStyle(tint)
            Text(label).font(.phFootnote).foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity, minHeight: 76)
        .phCard(padding: PHSpacing.s)
        .accessibilityElement(children: .combine)
    }

    private func openChat() {
        guard let user = session.currentUser, let uid = user.id else { return }
        isOpeningChat = true
        Task {
            do {
                chat = try await CommunityEventService().openChat(for: event, hostId: uid, hostName: user.fullName)
            } catch {
                errorMessage = "Couldn't open the event chat. \(error.localizedDescription)"
            }
            isOpeningChat = false
        }
    }

    private func cancelEvent() {
        isWorking = true
        Task {
            do {
                try await CommunityEventService().cancel(event, hostName: session.currentUser?.fullName ?? "The host")
                onChange()
                dismiss()
            } catch {
                errorMessage = "Couldn't cancel the event. \(error.localizedDescription)"
            }
            isWorking = false
        }
    }

    private func reload() async {
        if let fresh = try? await CommunityEventService().event(id: event.id) { event = fresh }
    }
}
