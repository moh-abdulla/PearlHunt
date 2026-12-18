import SwiftUI

struct HelpCenterView: View {
    let columns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                
                // Search Bar
                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                    TextField("Search help articles", text: .constant(""))
                }
                .padding(12)
                .background(Color(UIColor.secondarySystemGroupedBackground))
                .cornerRadius(10)
                .padding(.horizontal)
                
                // Topics Grid
                Text("TOPICS")
                    .font(.caption).bold()
                    .foregroundColor(.secondary)
                    .padding(.horizontal)
                
                LazyVGrid(columns: columns, spacing: 16) {
                    TopicCard(icon: "ticket", title: "Bookings & refunds")
                    TopicCard(icon: "person", title: "Account & login")
                    TopicCard(icon: "storefront", title: "For providers")
                    TopicCard(icon: "person.3", title: "Community events")
                    TopicCard(icon: "shield", title: "Safety & reporting")
                    TopicCard(icon: "rosette", title: "Badges & rewards")
                }
                .padding(.horizontal)
                
                // Support Links
                VStack(spacing: 0) {
                    Link(destination: URL(string: "mailto:support@pearlhunt.com")!) {
                        SupportRow(icon: "bubble.left", title: "Contact support", subtitle: "Replies within 24 hours")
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
        .navigationTitle("Help center")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TopicCard: View {
    let icon: String
    let title: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon)
                .foregroundColor(.red)
                .frame(width: 32, height: 32)
                .background(Color.red.opacity(0.1))
                .clipShape(Circle())
            
            Text(title)
                .font(.subheadline).bold()
                .foregroundColor(.primary)
                .multilineTextAlignment(.leading)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.gray.opacity(0.2), lineWidth: 1))
    }
}

struct SupportRow: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .foregroundColor(.primary)
                .frame(width: 36, height: 36)
                .background(Color(UIColor.tertiarySystemGroupedBackground))
                .clipShape(Circle())
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title).foregroundColor(.primary)
                Text(subtitle).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
                .font(.system(size: 14, weight: .semibold))
        }
        .padding()
    }
}
