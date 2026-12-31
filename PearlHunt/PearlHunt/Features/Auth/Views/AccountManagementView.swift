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
                    NavigationLink(destination: DownloadDataView()) {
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
        .alert("Delete your account?", isPresented: $showDeleteConfirmation) {
            Button("Cancel", role: .cancel) { }
            Button("Delete my account", role: .destructive) {
                Task { await deleteAccount() }
            }
        } message: {
            Text("This permanently removes your profile and photo, Hobby Log entries and badges, friends, messages and posts, and bookings and reviews. This can't be undone.")
        }
        .alert("Couldn't delete account", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage ?? "")
        }
        .overlay {
            if isLoading {
                ProgressView("Deleting…")
                    .padding(20)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
            }
        }
    }
    
    private func deleteAccount() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            if let uid = session.currentUser?.id {
                // Free the username first, so someone else can use it later.
                await UsernameService().release(session.currentUser?.username, uid: uid)
                try await UserService().deleteUserData(uid: uid)
            }
            try await Auth.auth().currentUser?.delete()
        } catch {
            errorMessage = "For your security, please log out, log back in, and then delete your account."
        }
    }
}
