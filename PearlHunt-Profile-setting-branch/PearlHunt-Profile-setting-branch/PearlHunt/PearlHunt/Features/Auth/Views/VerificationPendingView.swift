import SwiftUI
import FirebaseAuth

struct VerificationPendingView: View {
    @Environment(SessionStore.self) private var session
    @State private var isLoading = false
    @State private var message: String?
    
    var body: some View {
        VStack(spacing: PHSpacing.l) {
            Spacer()
            
            Image(systemName: "envelope.badge")
                .font(.system(size: 60))
                .foregroundColor(.phBrand)
            
            Text("Verify Your Email")
                .font(.title2).bold()
                .foregroundColor(.phInk)
            
            Text("We sent a verification link to\n\(Auth.auth().currentUser?.email ?? "your email").\nPlease check your inbox and click the link.")
                .font(.subheadline)
                .foregroundColor(.phInk2)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            
            if let message = message {
                Text(message)
                    .font(.caption)
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
            }
            
            PHButton("I've Verified My Email", isLoading: isLoading) {
                Task { await checkVerification() }
            }
            .padding(.top, PHSpacing.m)
            
            Button("Resend Email") {
                Task { await resendEmail() }
            }
            .font(.footnote)
            .foregroundColor(.phInk2)
            
            Spacer()
            
            Button("Log Out") {
                try? Auth.auth().signOut()
            }
            .font(.footnote)
            .foregroundColor(.red)
            .padding(.bottom)
        }
        .padding(PHSpacing.l)
        .phScreenBackground()
    }
    
    private func checkVerification() async {
        isLoading = true
        defer { isLoading = false }
        
        do {
            try await Auth.auth().currentUser?.reload()
            if Auth.auth().currentUser?.isEmailVerified == true {
                await session.refreshUser()
            } else {
                message = "Email not verified yet. Please check your inbox."
            }
        } catch {
            message = "Failed to check status. Please try again."
        }
    }
    
    private func resendEmail() async {
        do {
            try await Auth.auth().currentUser?.sendEmailVerification()
            message = "Verification email resent. Please check your inbox."
        } catch {
            message = "Failed to resend. Try again later."
        }
    }
}
