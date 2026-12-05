import SwiftUI

struct SettingsMainView: View {
    // Saves the data permanently to the device
    @AppStorage("savedProfileImage") private var savedProfileImage: Data?
    @AppStorage("savedName") private var savedName: String = "Sara Ahmed"
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // 1. User Profile Card
                NavigationLink(destination: EditProfileView()) {
                    HStack(spacing: 16) {
                        
                        // Check if an image is saved
                        if let imageData = savedProfileImage, let uiImage = UIImage(data: imageData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 56, height: 56)
                                .clipShape(Circle())
                        } else {
                            // Fallback to dynamic initials if no image is saved
                            Text(getInitials(from: savedName))
                                .font(.title3).bold()
                                .foregroundColor(.red)
                                .frame(width: 56, height: 56)
                                .background(Color.red.opacity(0.1))
                                .clipShape(Circle())
                        }
                        
                        VStack(alignment: .leading, spacing: 4) {
                            // Pull the name dynamically
                            Text(savedName)
                                .font(.headline).foregroundColor(.primary)
                            Text("Edit profile").font(.subheadline).foregroundColor(.red)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundColor(.secondary).font(.system(size: 14, weight: .semibold))
                    }
                    .padding(16)
                    .background(Color(UIColor.secondarySystemGroupedBackground))
                    .cornerRadius(14)
                }
                .padding(.horizontal)
                .padding(.top, 10)
                
                // 2. Preferences List
                Text("PREFERENCES")
                    .font(.caption).bold()
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                VStack(spacing: 0) {
                    SettingsRow(icon: "sun.max", title: "Appearance", trailingText: "System", destination: AppearanceView())
                    Divider().padding(.leading, 60) // <--- FIXED TYPO HERE
                    SettingsRow(icon: "lock", title: "Privacy & visibility", destination: PrivacyView())
                    Divider().padding(.leading, 60) // <--- FIXED TYPO HERE
                    SettingsRow(icon: "bell", title: "Notifications", destination: NotificationsView())
                }
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .padding(.horizontal)
            }
            .padding(.bottom, 40)
        }
    }
    
    // Helper to get initials (e.g. "Ali Khamis" -> "AK")
    private func getInitials(from name: String) -> String {
        let parts = name.split(separator: " ")
        let initials = parts.prefix(2).map { String($0.prefix(1)) }
        return initials.joined().uppercased()
    }
}

// Reusable Row Component
struct SettingsRow<Destination: View>: View {
    let icon: String
    let title: String
    var trailingText: String? = nil
    let destination: Destination
    
    var body: some View {
        NavigationLink(destination: destination) {
            HStack(spacing: 16) {
                Image(systemName: icon)
                    .foregroundColor(.primary)
                    .frame(width: 36, height: 36)
                    .background(Color(UIColor.tertiarySystemGroupedBackground))
                    .clipShape(Circle())
                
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
