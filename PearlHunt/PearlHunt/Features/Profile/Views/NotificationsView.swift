import SwiftUI

struct NotificationsView: View {
    @State private var bookings = true
    @State private var badgeUnlocks = true
    @State private var friendRequests = true
    @State private var communityMessages = false
    @State private var waitlistOffers = true
    
    var body: some View {
        Form {
            Section(header: Text("PUSH NOTIFICATIONS")) {
                Toggle("Bookings", isOn: $bookings).tint(.red)
                Toggle("Badge unlocks", isOn: $badgeUnlocks).tint(.red)
                Toggle("Friend requests", isOn: $friendRequests).tint(.red)
                Toggle("Community messages", isOn: $communityMessages).tint(.red)
                Toggle("Waitlist offers", isOn: $waitlistOffers).tint(.red)
            }
        }
        // THIS FIXES THE BACKGROUND COLOR
        .scrollContentBackground(.hidden)
        .background(Color(red: 0.97, green: 0.96, blue: 0.94).ignoresSafeArea())
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }
}
