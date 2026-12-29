import SwiftUI

/// Prototype: NotificationSettings_Hadi_202402220
/// Push notification choices, saved to `users/{uid}.preferences.notifications`
/// so they're kept after closing the app and on other devices.
struct NotificationsView: View {
    @Environment(SessionStore.self) private var session

    private struct Option: Identifiable {
        let id: String          // key saved in Firestore
        let title: String
        let subtitle: String
        let defaultOn: Bool
    }

    private let options: [Option] = [
        Option(id: "bookings", title: "Bookings", subtitle: "Confirmations and reminders", defaultOn: true),
        Option(id: "badgeUnlocks", title: "Badge unlocks", subtitle: "When you earn a new badge", defaultOn: true),
        Option(id: "friendRequests", title: "Friend requests", subtitle: "New requests and accepted friends", defaultOn: true),
        Option(id: "communityMessages", title: "Community messages", subtitle: "Chats and group messages", defaultOn: false),
        Option(id: "waitlistOffers", title: "Waitlist offers", subtitle: "Open spots — you have 15 minutes to confirm", defaultOn: true)
    ]

    @State private var values: [String: Bool] = [:]
    @State private var isLoaded = false
    @State private var errorMessage: String?

    private let userService = UserService()

    var body: some View {
        Form {
            Section(header: Text("PUSH NOTIFICATIONS")) {
                ForEach(options) { option in
                    Toggle(isOn: binding(for: option)) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(option.title)
                            Text(option.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(Color.phBrand)
                    .disabled(!isLoaded)
                }
            }
            if let errorMessage {
                Text(errorMessage).font(.caption).foregroundStyle(Color.phBrand)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
        .overlay { if !isLoaded { ProgressView() } }
        .task { await load() }
    }

    private func binding(for option: Option) -> Binding<Bool> {
        Binding(
            get: { values[option.id] ?? option.defaultOn },
            set: { newValue in
                values[option.id] = newValue
                save(option.id, newValue)
            }
        )
    }

    private func load() async {
        guard let uid = session.currentUser?.id else { isLoaded = true; return }
        let saved = await userService.preferences(uid: uid, group: "notifications")
        for option in options {
            values[option.id] = saved[option.id] as? Bool ?? option.defaultOn
        }
        isLoaded = true
    }

    private func save(_ key: String, _ value: Bool) {
        guard let uid = session.currentUser?.id else { return }
        Task {
            do {
                try await userService.setPreference(uid: uid, group: "notifications", key: key, value: value)
                errorMessage = nil
            } catch {
                errorMessage = "Couldn't save. Check your connection and try again."
            }
        }
    }
}
