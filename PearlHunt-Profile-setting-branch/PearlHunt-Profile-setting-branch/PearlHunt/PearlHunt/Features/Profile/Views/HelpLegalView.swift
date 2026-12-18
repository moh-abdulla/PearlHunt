import SwiftUI

struct HelpLegalView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // SUPPORT Section
                Text("SUPPORT")
                    .font(.caption).bold()
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                VStack(spacing: 0) {
                    NavigationLink(destination: HelpCenterView()) {
                        HelpRow(icon: "questionmark.circle", title: "Help Center")
                    }
                }
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(14)
                .padding(.horizontal)
                
                // LEGAL Section
                Text("LEGAL")
                    .font(.caption).bold()
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                VStack(spacing: 0) {
                    NavigationLink(destination: LegalView(isTerms: true)) {
                        HelpRow(icon: "doc.text", title: "Terms of Use")
                    }
                    Divider().padding(.leading, 60)
                    
                    NavigationLink(destination: LegalView(isTerms: false)) {
                        HelpRow(icon: "shield", title: "Privacy Policy")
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
        .navigationTitle("Help & legal")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HelpRow: View {
    let icon: String
    let title: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .foregroundColor(.primary)
                .frame(width: 36, height: 36)
                .background(Color(UIColor.tertiarySystemGroupedBackground))
                .clipShape(Circle())
            
            Text(title).foregroundColor(.primary)
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
                .font(.system(size: 14, weight: .semibold))
        }
        .padding()
    }
}
