import SwiftUI
import FirebaseAuth

struct ChangePasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Current Password")) {
                    SecureField("Current Password", text: $currentPassword)
                }
                
                Section(header: Text("New Password")) {
                    SecureField("New Password (6+ characters)", text: $newPassword)
                    SecureField("Confirm New Password", text: $confirmPassword)
                }
                
                if let errorMessage {
                    Text(errorMessage).foregroundColor(.red).font(.caption)
                }
                if let successMessage {
                    Text(successMessage).foregroundColor(.green).font(.caption)
                }
                
                Section {
                    Button(action: { Task { await updatePassword() } }) {
                        if isLoading { ProgressView() } else { Text("Update Password") }
                    }
                    .disabled(newPassword != confirmPassword || newPassword.count < 6)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Change Password")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
    
    private func updatePassword() async {
        guard let user = Auth.auth().currentUser, let email = user.email else { return }
        isLoading = true
        errorMessage = nil
        successMessage = nil
        defer { isLoading = false }
        
        guard newPassword == confirmPassword else {
            errorMessage = "Passwords do not match."
            return
        }
        
        do {
            let credential = EmailAuthProvider.credential(withEmail: email, password: currentPassword)
            try await user.reauthenticate(with: credential)
            try await user.updatePassword(to: newPassword)
            successMessage = "Password updated successfully!"
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { dismiss() }
        } catch {
            errorMessage = error.friendlyMessage
        }
    }
}
