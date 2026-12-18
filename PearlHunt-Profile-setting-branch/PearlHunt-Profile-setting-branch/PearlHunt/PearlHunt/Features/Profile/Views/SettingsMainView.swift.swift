import SwiftUI
import FirebaseAuth

struct SettingsMainView: View {
    @Environment(SessionStore.self) private var session
    @AppStorage("savedProfileImage") private var savedProfileImage: Data?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // 1. Profile Card
                NavigationLink(destination: EditProfileView()) {
                    HStack(spacing: 16) {
                        if let imageData = savedProfileImage, let uiImage = UIImage(data: imageData) {
                            Image(uiImage: uiImage).resizable().scaledToFill()
                                .frame(width: 56, height: 56).clipShape(Circle())
                        } else {
                            Text(getInitials(from: session.currentUser?.fullName ?? "Sara Ahmed"))
                                .font(.title3).bold().foregroundColor(.red)
                                .frame(width: 56, height: 56).background(Color.red.opacity(0.1)).clipShape(Circle())
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.currentUser?.fullName ?? "Sara Ahmed")
                                .font(.headline).foregroundColor(.primary)
                            Text("Edit profile").font(.subheadline).foregroundColor(.red)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundColor(.secondary).font(.system(size: 14, weight: .semibold))
                    }
                    .padding(16).background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14)
                }
                .padding(.horizontal).padding(.top, 10)
                
                // 2. Account Section
                Text("ACCOUNT").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                VStack(spacing: 0) {
                    SettingsRow(icon: "person.crop.circle", title: "Account Management", destination: AccountManagementView())
                    Divider().padding(.leading, 60)
                    SettingsRow(icon: "nosign", title: "Blocked Users", destination: BlockedUsersView())
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal)
                
                // 3. Preferences Section
                Text("PREFERENCES").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                VStack(spacing: 0) {
                    SettingsRow(icon: "sun.max", title: "Appearance", trailingText: "System", destination: AppearanceView())
                    Divider().padding(.leading, 60)
                    SettingsRow(icon: "lock", title: "Privacy & visibility", destination: PrivacyView())
                    Divider().padding(.leading, 60)
                    SettingsRow(icon: "bell", title: "Notifications", destination: NotificationsView())
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal)
                
                // 4. About Section
                Text("ABOUT").font(.caption).bold().foregroundColor(.secondary).padding(.horizontal)
                VStack(spacing: 0) {
                    SettingsRow(icon: "questionmark.circle", title: "Help & legal", destination: HelpLegalView())
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal)
                
                // 5. Log Out Button
                VStack(spacing: 0) {
                    Button(action: {
                        try? Auth.auth().signOut()
                    }) {
                        HStack {
                            Image(systemName: "rectangle.portrait.and.arrow.right").foregroundColor(.red)
                            Text("Log out").foregroundColor(.red).fontWeight(.medium)
                            Spacer()
                        }
                        .padding()
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground)).cornerRadius(14).padding(.horizontal).padding(.top, 8)
            }
            .padding(.bottom, 40)
        }
        .background(Color("AppBackground").ignoresSafeArea())
        .onAppear { Task { await session.refreshUser() } }
    }
    
    private func getInitials(from name: String) -> String {
        let parts = name.split(separator: " ")
        let initials = parts.prefix(2).map { String($0.prefix(1)) }
        return initials.joined().uppercased()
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
