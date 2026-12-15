import SwiftUI
import FirebaseAuth

struct AccountManagementView: View {
    @Environment(SessionStore.self) private var session
    @State private var showChangeEmail = false
    @State private var showChangePassword = false
    @State private var showDeleteConfirmation = false
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // SIGN-IN DETAILS
                Text("SIGN-IN DETAILS")
                    .font(.caption).bold()
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                VStack(spacing: 0) {
                    Button(action: { showChangeEmail = true }) {
                        HStack(spacing: 16) {
                            Image(systemName: "envelope")
                                .foregroundColor(.primary)
                                .frame(width: 36, height: 36)
                                .background(Color(UIColor.tertiarySystemGroupedBackground))
                                .clipShape(Circle())
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Edit email").foregroundColor(.primary)
                                Text(Auth.auth().currentUser?.email ?? "sara@email.com")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                        .padding()
                    }
                    
                    Divider().padding(.leading, 60)
                    
                    Button(action: { showChangePassword = true }) {
                        HStack(spacing: 16) {
                            Image(systemName: "lock")
                                .foregroundColor(.primary)
                                .frame(width: 36, height: 36)
                                .background(Color(UIColor.tertiarySystemGroupedBackground))
                                .clipShape(Circle())
                            
                            Text("Change password").foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                        .padding()
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .padding(.horizontal)
                
                // YOUR DATA
                Text("YOUR DATA")
                    .font(.caption).bold()
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                VStack(spacing: 0) {
                    Button(action: { /* Download Data Logic */ }) {
                        HStack(spacing: 16) {
                            Image(systemName: "arrow.down.doc")
                                .foregroundColor(.primary)
                                .frame(width: 36, height: 36)
                                .background(Color(UIColor.tertiarySystemGroupedBackground))
                                .clipShape(Circle())
                            
                            Text("Download my personal data").foregroundColor(.primary)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                        .padding()
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .padding(.horizontal)
                
                // DANGER ZONE
                Text("DANGER ZONE")
                    .font(.caption).bold()
                    .foregroundColor(.red)
                    .padding(.horizontal)
                
                VStack(spacing: 0) {
                    Button(action: { showDeleteConfirmation = true }) {
                        HStack(spacing: 16) {
                            Image(systemName: "trash")
                                .foregroundColor(.red)
                                .frame(width: 36, height: 36)
                                .background(Color.red.opacity(0.1))
                                .clipShape(Circle())
                            
                            Text("Delete account").foregroundColor(.red)
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                        .padding()
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .padding(.horizontal)
                
            }
            .padding(.top, 10)
            .padding(.bottom, 40)
        }
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Account management")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showChangeEmail) { ChangeEmailView() }
        .sheet(isPresented: $showChangePassword) { ChangePasswordView() }
        .alert("Delete Account", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                Task { await deleteAccount() }
            }
        } message: {
            Text("This will permanently delete your account and all your data. This action cannot be undone.")
        }
    }
    
    private func deleteAccount() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            if let uid = session.currentUser?.id {
                try await UserService().deleteUserData(uid: uid)
            }
            try await Auth.auth().currentUser?.delete()
        } catch {
            errorMessage = "Failed to delete account. You may need to log out and log back in first."
        }
    }
}
