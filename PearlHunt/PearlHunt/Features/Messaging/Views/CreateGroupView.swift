import SwiftUI

/// Prototype: CreateGroup_Hadi_202402220
/// Name the group, tick the people to add, tap "Create group".
struct CreateGroupView: View {
    @Environment(SessionStore.self) private var session

    let contacts: [ChatContact]
    let onCreated: (Conversation) -> Void

    @State private var groupName = ""
    @State private var selected: Set<String> = []
    @State private var search = ""
    @State private var errorMessage: String?

    private let service = ChatService()

    private var trimmedName: String {
        groupName.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canCreate: Bool {
        !trimmedName.isEmpty && !selected.isEmpty
    }

    private var filtered: [ChatContact] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return contacts }
        return contacts.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Group name")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.leading, 4)
                    TextField("e.g. Saar Potters", text: $groupName)
                        .font(.subheadline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .background(Color(UIColor.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                        )
                }

                ChatSearchField(placeholder: "Search people", text: $search)

                ChatSectionHeader(title: "Add people · \(selected.count) selected")

                ChatCard {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, contact in
                        if index > 0 { Divider().padding(.leading, 62) }
                        Button {
                            toggle(contact.id)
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
            .padding(16)
        }
        .background(Color.phBackground.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) {
            Button(action: create) {
                Text("Create group")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(canCreate ? Color.phBrand : Color.phBrand.opacity(0.4),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .disabled(!canCreate)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.phBackground)
        }
        .navigationTitle("New group")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Couldn't create group", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
    }

    private func toggle(_ id: String) {
        if selected.contains(id) { selected.remove(id) } else { selected.insert(id) }
    }

    private func create() {
        guard canCreate, let user = session.currentUser, let uid = user.id else { return }
        let members = contacts.filter { selected.contains($0.id) }
        do {
            let conversation = try service.createGroup(name: trimmedName, myId: uid,
                                                       myName: user.fullName, members: members)
            onCreated(conversation)
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
