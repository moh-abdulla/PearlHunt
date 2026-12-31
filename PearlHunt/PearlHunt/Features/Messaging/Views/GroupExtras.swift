import SwiftUI

// F6 · In-App Messaging — Hadi Abbas
// Group extras: creating polls, seeing poll votes, group settings (admins), and @mention suggestions.

// MARK: - Create a poll

struct PollComposerSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onSend: (ChatPoll) async -> Void

    @State private var question = ""
    @State private var options = ["", ""]
    @State private var allowsMultiple = false
    @State private var isSending = false
    @FocusState private var focused: Int?

    private var cleanOptions: [String] {
        options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
    }
    private var canSend: Bool {
        !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && cleanOptions.count >= 2
            && Set(cleanOptions.map { $0.lowercased() }).count == cleanOptions.count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Question") {
                    TextField("Ask a question", text: $question, axis: .vertical)
                        .lineLimit(1...3)
                        .focused($focused, equals: -1)
                }
                Section {
                    ForEach(options.indices, id: \.self) { index in
                        HStack {
                            TextField("Option \(index + 1)", text: $options[index])
                                .focused($focused, equals: index)
                                .submitLabel(index == options.count - 1 ? .done : .next)
                                .onSubmit { focused = index + 1 < options.count ? index + 1 : nil }
                            if options.count > 2 {
                                Button {
                                    options.remove(at: index)
                                } label: {
                                    Image(systemName: "minus.circle.fill").foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove option \(index + 1)")
                            }
                        }
                    }
                    if options.count < 6 {
                        Button("Add option", systemImage: "plus.circle") {
                            options.append("")
                            focused = options.count - 1
                        }
                    }
                } header: {
                    Text("Options")
                } footer: {
                    Text("2 to 6 options, each different.")
                }
                Section {
                    Toggle("Allow more than one answer", isOn: $allowsMultiple)
                        .tint(Color.phBrand)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Create poll")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        Task {
                            isSending = true
                            let poll = ChatPoll(question: question.trimmingCharacters(in: .whitespacesAndNewlines),
                                                options: cleanOptions, allowsMultiple: allowsMultiple)
                            await onSend(poll)
                            dismiss()
                        }
                    }
                    .disabled(!canSend || isSending)
                }
            }
            .onAppear { focused = -1 }
        }
    }
}

// MARK: - Poll votes

/// Who voted for each option.
struct PollVotesSheet: View {
    @Environment(\.dismiss) private var dismiss
    let message: ChatMessage
    let memberNames: [String: String]
    let myId: String

    var body: some View {
        NavigationStack {
            List {
                if let poll = message.poll {
                    Section {
                        Text(poll.question).font(.headline)
                    }
                    ForEach(Array(poll.options.enumerated()), id: \.offset) { index, option in
                        let voters = (message.votes ?? [:]).filter { $0.value.contains(index) }.map(\.key)
                        Section {
                            if voters.isEmpty {
                                Text("No votes").foregroundStyle(.secondary)
                            }
                            ForEach(voters.sorted { (memberNames[$0] ?? "") < (memberNames[$1] ?? "") }, id: \.self) { uid in
                                HStack(spacing: 12) {
                                    ChatAvatar(name: memberNames[uid] ?? "Member", seed: uid, size: 30)
                                    Text(uid == myId ? "You" : (memberNames[uid] ?? "Member"))
                                        .font(.subheadline)
                                }
                            }
                        } header: {
                            Text("\(option) · \(voters.count) vote\(voters.count == 1 ? "" : "s")")
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Poll votes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Group settings (admins only)

struct GroupSettingsView: View {
    let store: ChatStore
    @State private var settings = GroupSettings()
    @State private var loaded = false

    var body: some View {
        Form {
            Section {
                permissionRow("Send messages", systemImage: "bubble.left", isOn: $settings.onlyAdminsSend)
                permissionRow("Edit group info", systemImage: "pencil",
                              detail: "Name and photo", isOn: $settings.onlyAdminsEditInfo)
                permissionRow("Add members", systemImage: "person.badge.plus", isOn: $settings.onlyAdminsAdd)
            } header: {
                Text("Who can…")
            } footer: {
                Text("Turn a setting on to allow only admins.")
            }
            Section {
                permissionRow("Create polls", systemImage: "chart.bar", isOn: $settings.onlyAdminsPolls)
                permissionRow("Mention @everyone", systemImage: "at",
                              detail: "Notifies the whole group", isOn: $settings.onlyAdminsMentionEveryone)
            } footer: {
                Text("Admins can always do everything. The group's creator is always an admin.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Group settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            settings = store.conversation.settings ?? GroupSettings()
            loaded = true
        }
        .onChange(of: settings) { _, newValue in
            guard loaded else { return }
            Task { await store.saveSettings(newValue) }
        }
    }

    private func permissionRow(_ title: String, systemImage: String, detail: String? = nil,
                               isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Label(title, systemImage: systemImage)
                Text(isOn.wrappedValue ? "Only admins" : "Everyone\(detail.map { " · \($0)" } ?? "")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .tint(Color.phBrand)
    }
}

// MARK: - @mention suggestions

/// The list above the keyboard after typing "@" in a group.
struct MentionSuggestions: View {
    struct Person: Identifiable {
        let id: String
        let name: String
    }

    let people: [Person]
    let showsEveryone: Bool
    let onPick: (Person?) -> Void     // nil = @everyone

    var body: some View {
        VStack(spacing: 0) {
            if showsEveryone {
                row(icon: AnyView(Image(systemName: "person.3.fill")
                        .foregroundStyle(Color.phBrand)
                        .frame(width: 28, height: 28)
                        .background(Color.phBrandTint, in: Circle())),
                    title: "everyone", subtitle: "Notify the whole group") { onPick(nil) }
            }
            ForEach(people) { person in
                if showsEveryone || person.id != people.first?.id { Divider().padding(.leading, 52) }
                row(icon: AnyView(ChatAvatar(name: person.name, seed: person.id, size: 28)),
                    title: person.name, subtitle: nil) { onPick(person) }
            }
        }
        .background(Color(UIColor.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.secondary.opacity(0.2)))
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
    }

    private func row(icon: AnyView, title: String, subtitle: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                icon
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.subheadline).foregroundStyle(Color.primary)
                    if let subtitle {
                        Text(subtitle).font(.caption2).foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
