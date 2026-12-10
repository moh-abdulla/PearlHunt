import SwiftUI
import FirebaseAuth

struct ChangeEmailView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var newEmail = ""
    @State private var currentPassword = ""
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var successMessage: String?
    
    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("New Email Address")) {
                    TextField("New Email", text: $newEmail)
                        .keyboardType(.emailAddress)
                        .autocapitalization(.none)
                }
                
                Section(header: Text("Current Password"), footer: Text("For security, please enter your current password.")) {
                    SecureField("Current Password", text: $currentPassword)
                }
                
                if let errorMessage {
                    Text(errorMessage).foregroundColor(.red).font(.caption)
                }
                if let successMessage {
                    Text(successMessage).foregroundColor(.green).font(.caption)
                }
                
                Section {
                    Button(action: { Task { await updateEmail() } }) {
                        if isLoading { ProgressView() } else { Text("Update Email") }
                    }
                }
            }
            .navigationTitle("Change Email")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
    
    private func updateEmail() async {
        guard let user = Auth.auth().currentUser, let email = user.email else { return }
        isLoading = true
        errorMessage = nil
        successMessage = nil
        defer { isLoading = false }
        
        do {
            let credential = EmailAuthProvider.credential(withEmail: email, password: currentPassword)
            try await user.reauthenticate(with: credential)
            try await user.updateEmail(to: newEmail)
            successMessage = "Email updated successfully! Please verify your new email."
            try await user.sendEmailVerification()
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { dismiss() }
        } catch {
            errorMessage = error.friendlyMessage
        }
    }
}
