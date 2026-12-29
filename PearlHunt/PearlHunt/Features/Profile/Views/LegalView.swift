import SwiftUI

struct LegalView: View {
    @Environment(\.dismiss) private var dismiss
    var isTerms: Bool
    @State private var selectedTab = 0
    
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Legal", selection: $selectedTab) {
                    Text("Terms of Use").tag(0)
                    Text("Privacy Policy").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if selectedTab == 0 {
                            TermsContent()
                        } else {
                            PrivacyContent()
                        }
                    }
                    .padding()
                }
            }
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle(selectedTab == 0 ? "Terms of Use" : "Privacy Policy")
            .onAppear { selectedTab = isTerms ? 0 : 1 }   // open on the tab that was tapped
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.gray)
                            .font(.title2)
                    }
                }
            }
        }
    }
}

struct TermsContent: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("1. Using PearlHunt").font(.headline)
            Text("PearlHunt helps you discover, book and record hobbies and experiences in Bahrain. You must be 16 or older to create an account.")
                .foregroundColor(.secondary)
            
            Text("2. Bookings").font(.headline)
            Text("Bookings are made with independent Activity Providers. Each listing shows its own price and cancellation policy.")
                .foregroundColor(.secondary)
            
            Text("3. Your content").font(.headline)
            Text("You own the photos, notes and reviews you add. Public content can be seen by other users and may be moderated.")
                .foregroundColor(.secondary)
            
            Text("4. Community rules").font(.headline)
            Text("Be respectful. Spam, harassment and misleading content can be reported and removed by admins.")
                .foregroundColor(.secondary)
            
            Spacer()
            
            Button(action: { dismiss() }) {
                Text("I Understand")
                    .font(.headline)
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color.red)
                    .cornerRadius(12)
            }
            .padding(.top)
        }
    }
}

struct PrivacyContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("1. Data We Collect").font(.headline)
            Text("We collect your name, email, and profile details to create your account and personalize your experience.")
                .foregroundColor(.secondary)
            
            Text("2. How We Use It").font(.headline)
            Text("Your data is used to process bookings, show your profile to friends, and improve the app.")
                .foregroundColor(.secondary)
            
            Text("3. Sharing").font(.headline)
            Text("We do not sell your data. We only share necessary details with Activity Providers when you make a booking.")
                .foregroundColor(.secondary)
        }
    }
}
