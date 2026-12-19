import SwiftUI

// this will be shown inside the profile tab, profile already uses NavigationStack
struct HobbyLogHomeView: View {
    var body: some View {
        PlaceholderContent(systemImage: "book.closed")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        MyBookingsView()
                    } label: {
                        Image(systemName: "ticket")
                    }
                    .accessibilityLabel("My bookings")
                }
            }
    }
}

#Preview {
    NavigationStack { HobbyLogHomeView() }
        .environment(SessionStore())
}
