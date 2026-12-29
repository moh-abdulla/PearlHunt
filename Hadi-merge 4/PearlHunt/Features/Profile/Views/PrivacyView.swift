import SwiftUI

/// Prototype: Privacy_Hadi_202402220
/// Default visibility for new Hobby Log entries and posts, saved to `users/{uid}.preferences.privacy`.
/// F4 (Hobby Log) and F8 (posts) can read these as the starting choice when someone shares.
struct PrivacyView: View {
    @Environment(SessionStore.self) private var session

    @State private var hobbyVisibility = "Friends only"
    @State private var postVisibility = "Public"
    @State private var isLoaded = false
    @State private var errorMessage: String?

    private let choices = ["Public", "Friends only", "Private"]
    private let userService = UserService()

    var body: some View {
        Form {
            Section(header: Text("DEFAULT VISIBILITY")) {
                picker("New Hobby Log entries", selection: $hobbyVisibility, key: "hobbyLogDefault")
                picker("New posts", selection: $postVisibility, key: "postDefault")
            }

            Section {
                Text("You can still change visibility on each entry or post when you share it.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Section(header: Text("BLOCKED USERS")) {
                NavigationLink {
                    BlockedUsersView()
                } label: {
                    HStack {
                        Label("Blocked users", systemImage: "nosign")
                        Spacer()
                        Text("\(BlockList.shared.blockedIds.count)")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(Color.phBrand)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Privacy & visibility")
        .navigationBarTitleDisplayMode(.inline)
        .disabled(!isLoaded)
        .task { await load() }
    }

    private func picker(_ title: String, selection: Binding<String>, key: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline)
            Picker(title, selection: Binding(
                get: { selection.wrappedValue },
                set: { newValue in
                    selection.wrappedValue = newValue
                    save(key, newValue)
                }
            )) {
                ForEach(choices, id: \.self) { Text($0).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        .padding(.vertical, 4)
    }

    private func load() async {
        guard let uid = session.currentUser?.id else { isLoaded = true; return }
        BlockList.shared.start(uid: uid)
        let saved = await userService.preferences(uid: uid, group: "privacy")
        hobbyVisibility = saved["hobbyLogDefault"] as? String ?? "Friends only"
        postVisibility = saved["postDefault"] as? String ?? "Public"
        isLoaded = true
    }

    private func save(_ key: String, _ value: String) {
        guard let uid = session.currentUser?.id else { return }
        Task {
            do {
                try await userService.setPreference(uid: uid, group: "privacy", key: key, value: value)
                errorMessage = nil
            } catch {
                errorMessage = "Couldn't save. Check your connection and try again."
            }
        }
    }
}
