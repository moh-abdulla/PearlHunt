import SwiftUI

/// F3 · Booking, Waitlist & Rescheduling — Mohamed Abdulla
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct BookingHomeView: View {
    var body: some View {
        TabPlaceholder(title: "My bookings", systemImage: "ticket")
    }
}

#Preview {
    BookingHomeView()
        .environment(SessionStore())
}
