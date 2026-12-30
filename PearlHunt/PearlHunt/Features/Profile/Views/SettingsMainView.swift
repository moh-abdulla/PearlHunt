import SwiftUI
import FirebaseAuth

/// Prototype: Settings_Hadi_202402220 (+ LogOutDialog_Hadi_202402220)
struct SettingsMainView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ThemeManager.self) private var themeManager
    @State private var showLogOutDialog = false

    private var user: AppUser? { session.currentUser }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                // 1. Profile card
                NavigationLink(destination: EditProfileView()) {
                    HStack(spacing: 16) {
                        ChatAvatar(name: user?.fullName ?? "?", seed: user?.id ?? "",
                                   photoURL: user?.photoURL, size: 56)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(user?.fullName ?? "")
                                .font(.headline).foregroundColor(.primary)
                            Text("Edit profile").font(.subheadline).foregroundStyle(Color.phBrand)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundColor(.secondary).font(.system(size: 14, weight: .semibold))
                    }
                    .padding(16).background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14)
                }
                .padding(.horizontal).padding(.top, 10)

                // 2. Preferences
                Text("PREFERENCES").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                VStack(spacing: 0) {
                    SettingsRow(icon: "sun.max", title: "Appearance", trailingText: themeManager.appTheme, destination: AppearanceView())
                    Divider().padding(.leading, 60)
                    SettingsRow(icon: "lock", title: "Privacy & visibility", destination: PrivacyView())
                    Divider().padding(.leading, 60)
                    SettingsRow(icon: "bell", title: "Notifications", destination: NotificationsView())
                    Divider().padding(.leading, 60)
                    SettingsRow(icon: "textformat.size", title: "Accessibility", destination: AccessibilitySettingsView())
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal)

                // 3. Account
                Text("ACCOUNT").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                VStack(spacing: 0) {
                    SettingsRow(icon: "person.crop.circle", title: "Account management", destination: AccountManagementView())
                    if user?.role != .explorer {
                        Divider().padding(.leading, 60)
                        SettingsRow(icon: "nosign", title: "Blocked users",
                                    trailingText: BlockList.shared.blockedIds.isEmpty ? nil : "\(BlockList.shared.blockedIds.count)",
                                    destination: BlockedUsersView())
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal)

                // 4. About
                Text("ABOUT").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                VStack(spacing: 0) {
                    SettingsRow(icon: "questionmark.circle", title: "Help & legal", destination: HelpLegalView())
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal)

                // 5. Log out (asks first)
                Button {
                    showLogOutDialog = true
                } label: {
                    HStack {
                        Image(systemName: "rectangle.portrait.and.arrow.right").foregroundStyle(Color.phBrand)
                        Text("Log out").foregroundStyle(Color.phBrand).fontWeight(.medium)
                        Spacer()
                    }
                    .padding()
                    .frame(minHeight: 44)
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal).padding(.top, 8)
            }
            .padding(.bottom, 40)
        }
        .background(Color("AppBackground").ignoresSafeArea())
        .alert("Log out of PearlHunt?", isPresented: $showLogOutDialog) {
            Button("Cancel", role: .cancel) {}
            Button("Log out", role: .destructive) { session.signOut() }
        } message: {
            Text("You'll need your email and password to log back in.")
        }
        .task {
            if let uid = user?.id { BlockList.shared.start(uid: uid) }
            await session.refreshUser()
        }
    }
}

struct SettingsRow<Destination: View>: View {
    let icon: String
    let title: String
    var trailingText: String? = nil
    let destination: Destination

    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 16) {
                Image(systemName: icon).foregroundColor(.primary).frame(width: 36, height: 36)
                    .background(Color(UIColor.tertiarySystemGroupedBackground)).clipShape(Circle())
                Text(title).foregroundColor(.primary)
                Spacer()
                if let trailingText = trailingText {
                    Text(trailingText).foregroundColor(.secondary).font(.subheadline)
                }
                Image(systemName: "chevron.right").foregroundColor(.secondary).font(.system(size: 14, weight: .semibold))
            }
            .padding()
        }
    }
}
