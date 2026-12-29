import SwiftUI

/// F5 · Authentication & Profile Settings — Hadi Abbas
/// The Profile tab. Explorers see two sections: Profile and Hobby Log (F4, Mohamed).
/// Providers, hosts and admins only see Profile.
struct ProfileHomeView: View {
    enum Section: String, CaseIterable {
        case profile = "Profile"
        case hobbyLog = "Hobby Log"
        case friends = "Friends"
    }

    @Environment(SessionStore.self) private var session
    @State private var section: Section = .profile

    private var showsHobbyLog: Bool {
        session.currentUser?.role == .explorer
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if showsHobbyLog {
                    Picker("Section", selection: $section) {
                        ForEach(Section.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, PHSpacing.l)
                    .padding(.vertical, PHSpacing.s)
                }

                if showsHobbyLog && section == .hobbyLog {
                    HobbyLogHomeView()      // F4 — Mohamed
                } else if showsHobbyLog && section == .friends {
                    F8FriendsHomeView()
                } else {
                    // F5 — Hadi: Replaced Placeholder with the actual Settings Menu
                    SettingsMainView()
                }
            }
            .phScreenBackground()
            .navigationTitle(showsHobbyLog ? section.rawValue : "Account")
            .toolbar {
                // F5: notifications inbox (bookings, friends, badges, group invites…)
                ToolbarItem(placement: .topBarTrailing) { NotificationsBellButton() }
            }
        }
    }
}

#Preview {
    ProfileHomeView()
        .environment(SessionStore())
}
