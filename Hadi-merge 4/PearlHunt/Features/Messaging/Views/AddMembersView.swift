import SwiftUI

/// "Add members" from Group info: tick people who aren't in the group yet.
struct AddMembersView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss

    let existingMemberIds: [String]
    let onAdd: ([ChatContact]) async -> Void

    @State private var contacts: [ChatContact] = []
    @State private var selected: Set<String> = []
    @State private var search = ""
    @State private var isLoading = true
    @State private var isAdding = false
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

                    ChatSectionHeader(title: "Add people · \(selected.count) selected")

                    if isLoading {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, 20)
                    } else if filtered.isEmpty {
                        Text(contacts.isEmpty ? "Everyone is already in this group." : "No one matches \"\(search)\".")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 20)
                    } else {
                        ChatCard {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { index, contact in
                                if index > 0 { Divider().padding(.leading, 62) }
                                Button {
                                    if selected.contains(contact.id) {
                                        selected.remove(contact.id)
                                    } else {
                                        selected.insert(contact.id)
                                    }
                                } label: {
                                    ContactRow(contact: contact) {
                                        Image(systemName: selected.contains(contact.id) ? "checkmark.square.fill" : "square")
                                            .font(.system(size: 20))
                                            .foregroundStyle(selected.contains(contact.id) ? Color.phBrand : Color.secondary)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityAddTraits(selected.contains(contact.id) ? .isSelected : [])
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(Color.phBackground.ignoresSafeArea())
            .navigationTitle("Add members")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isAdding {
                        ProgressView()
                    } else {
                        Button("Add") { add() }
                            .disabled(selected.isEmpty)
                    }
                }
            }
            .task { await load() }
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

    private func load() async {
        guard let uid = session.currentUser?.id else { return }
        do {
            let everyone = try await service.fetchContacts(excluding: uid)
            let blocked = BlockList.shared.blockedIds
            contacts = everyone.filter { !existingMemberIds.contains($0.id) && !blocked.contains($0.id) }
        } catch {
            errorMessage = error.localizedDescription
        }
        isLoading = false
    }

    private func add() {
        let members = contacts.filter { selected.contains($0.id) }
        isAdding = true
        Task {
            await onAdd(members)
            isAdding = false
            dismiss()
        }
    }
}
