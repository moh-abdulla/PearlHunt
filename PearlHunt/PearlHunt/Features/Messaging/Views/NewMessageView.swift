import SwiftUI

/// Prototype: NewMessage_Hadi_202402220
/// Pick a person to chat with, or go to "Create group".
/// Shown as a sheet; `onOpen` hands the chosen chat back to the messages list.
struct NewMessageView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    let onOpen: (Conversation) -> Void

    @State private var contacts: [ChatContact] = []
    @State private var isLoading = true
    @State private var search = ""
    @State private var openingId: String?
    @State private var errorMessage: String?

    private let service = ChatService()

    private var filtered: [ChatContact] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return contacts }
        return contacts.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ChatSearchField(placeholder: "Search people", text: $search)

                    NavigationLink {
                        CreateGroupView(contacts: contacts) { conversation in
                            onOpen(conversation)
                            dismiss()
                        }
                    } label: {
                        ChatCard {
                            HStack(spacing: 12) {
                                ChatAvatar(name: "", seed: "", isGroup: true, size: 36)
                                Text("Create group")
                                    .font(.subheadline)
                                    .foregroundStyle(Color.phBrand)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(contacts.isEmpty)

                    ChatSectionHeader(title: "People")

                    if isLoading {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 20)
                    } else if filtered.isEmpty {
                        Text(contacts.isEmpty ? "No other users yet." : "No one matches \"\(search)\".")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 20)
                    } else {
                        ChatCard {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, contact in
                                if index > 0 { Divider().padding(.leading, 62) }
                                Button {
                                    open(contact)
                                } label: {
                                    ContactRow(contact: contact) {
                                        if openingId == contact.id { ProgressView() }
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(openingId != nil)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.phBackground.ignoresSafeArea())
            .navigationTitle("New message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task { await loadContacts() }
            .alert("Something went wrong", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func loadContacts() async {
        guard let uid = session.currentUser?.id else { return }
        do {
            let blocked = BlockList.shared.blockedIds
            contacts = try await service.fetchContacts(excluding: uid).filter { !blocked.contains($0.id) }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func open(_ contact: ChatContact) {
        guard let user = session.currentUser, let uid = user.id else { return }
        openingId = contact.id
        Task {
            do {
                let conversation = try await service.openDirectChat(myId: uid, myName: user.fullName, with: contact)
                onOpen(conversation)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            openingId = nil
        }
    }
}

/// Rounded search box used in F6.
struct ChatSearchField: View {
    let placeholder: String
    @Binding var text: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField(placeholder, text: $text)
                .font(.subheadline)
                .autocorrectionDisabled()
            if !text.isEmpty {
                Button { text = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(UIColor.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
        )
    }
}
