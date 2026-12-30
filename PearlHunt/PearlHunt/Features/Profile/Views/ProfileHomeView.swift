import SwiftUI

/// F5 · Authentication & Profile Settings — Hadi Abbas
/// The Profile tab, like the prototype (Profile_… frames):
/// - Explorers: a header (photo, name, "12 experiences • 6 badges • 3 friends", bio),
///   then "Hobby Log | Friends" (F4 · Mohamed, F8 · Ali Khamis).
/// - Top-right: 🔔 notifications inbox and ⚙️ Settings (Edit profile, Privacy, Help…).
/// Providers, hosts and admins have no Hobby Log or Friends, so their Account tab shows Settings directly.
struct ProfileHomeView: View {
    enum Section: String, CaseIterable {
        case hobbyLog = "Hobby Log"
        case friends = "Friends"
    }

    @Environment(SessionStore.self) private var session
    @State private var section: Section = .hobbyLog
    @State private var experienceCount = 0
    @State private var badgeCount = 0
    @State private var friendCount = 0

    private var isExplorer: Bool {
        session.currentUser?.role == .explorer
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if isExplorer {
                    profileHeader
                        .padding(.horizontal, PHSpacing.l)
                        .padding(.top, PHSpacing.xs)

                    Picker("Section", selection: $section) {
                        ForEach(Section.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, PHSpacing.l)
                    .padding(.vertical, PHSpacing.s)

                    switch section {
                    case .hobbyLog: HobbyLogHomeView()      // F4 — Mohamed
                    case .friends: F8FriendsHomeView()      // F8 — Ali Khamis
                    }
                } else {
                    SettingsMainView()                      // F5 — Hadi
                }
            }
            .phScreenBackground()
            .navigationTitle(isExplorer ? "Profile" : "Account")
            // Refresh the counts when the tab opens and after switching sections (e.g. a new entry or friend).
            .task(id: section) { await loadCounts() }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    // F5: notifications inbox (bookings, friends, badges, group invites…)
                    NotificationsBellButton()
                    // F5: Settings, next to the bell (Explorers — others already see Settings here)
                    if isExplorer {
                        NavigationLink {
                            SettingsMainView()
                                .phScreenBackground()
                                .navigationTitle("Settings")
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            Image(systemName: "gearshape")
                        }
                        .accessibilityLabel("Settings")
                    }
                }
            }
        }
    }
}

private extension ProfileHomeView {
    /// Photo, name, counts and bio, like the prototype. Tapping it opens Edit profile.
    var profileHeader: some View {
        let user = session.currentUser
        let name = user?.fullName ?? "Your name"
        return NavigationLink {
            EditProfileView()
        } label: {
            HStack(alignment: .center, spacing: PHSpacing.m) {
                ChatAvatar(name: name, seed: user?.id ?? name, photoURL: user?.photoURL, size: 72)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(.phTitle2)
                        .foregroundStyle(Color.phInk)
                        .lineLimit(1)
                    Text(statsLine)
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    if let bio = user?.bio, !bio.isEmpty {
                        Text(bio)
                            .font(.phSubhead)
                            .foregroundStyle(Color.phInk)
                            .lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens Edit profile")
    }

    /// "12 experiences • 6 badges • 3 friends" (singular when it's 1).
    var statsLine: String {
        func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        return [count(experienceCount, "experience"), count(badgeCount, "badge"), count(friendCount, "friend")]
            .joined(separator: " • ")
    }

    /// Hobby Log entries (F4), active badges (F4/F10) and accepted friends (F8).
    func loadCounts() async {
        guard isExplorer, let uid = session.currentUser?.id else { return }
        async let entries = try? HobbyLogService().fetchEntries(userId: uid)
        async let awards = try? BadgeService().fetchAwards(userId: uid)
        async let friendships = try? f8LoadFriendships(uid)
        experienceCount = await entries?.count ?? experienceCount
        badgeCount = await awards?.active.count ?? badgeCount
        friendCount = await friendships?.filter { $0.status == "accepted" }.count ?? friendCount
    }
}

#Preview {
    ProfileHomeView()
        .environment(SessionStore())
}
