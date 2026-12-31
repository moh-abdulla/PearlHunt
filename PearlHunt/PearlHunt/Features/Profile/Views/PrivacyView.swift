import SwiftUI

/// Prototype: Privacy_Hadi_202402220
/// Default visibility for new Hobby Log entries, and "Hide my friends list",
/// saved to `users/{uid}.preferences.privacy`.
/// F4 (Hobby Log) can read the default as the starting choice when someone logs an activity.
/// The public profile (PublicProfileView) reads `hideFriends` before showing someone's friends.
struct PrivacyView: View {
    @Environment(SessionStore.self) private var session

    @State private var hobbyVisibility = "Friends only"
    @State private var hideFriends = false
    @State private var isLoaded = false
    @State private var errorMessage: String?

    private let choices = ["Public", "Friends only", "Private"]
    private let userService = UserService()

    var body: some View {
        Form {
            Section {
                picker("New Hobby Log entries", selection: $hobbyVisibility, key: "hobbyLogDefault")
            } header: {
                Text("DEFAULT VISIBILITY")
            } footer: {
                Text("You can still change visibility on each entry when you log it.")
            }

            Section {
                Toggle(isOn: Binding(
                    get: { hideFriends },
                    set: { newValue in
                        hideFriends = newValue
                        save("hideFriends", newValue)
                    }
                )) {
                    Label("Hide my friends list", systemImage: "person.2.slash")
                }
                .tint(Color.phBrand)
            } header: {
                Text("FRIENDS")
            } footer: {
                Text(hideFriends
                     ? "Other people can't see who your friends are or how many you have. You still see your own list."
                     : "People who open your profile can see your friends list.")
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
        hideFriends = saved["hideFriends"] as? Bool ?? false
        isLoaded = true
    }

    private func save(_ key: String, _ value: Any) {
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
