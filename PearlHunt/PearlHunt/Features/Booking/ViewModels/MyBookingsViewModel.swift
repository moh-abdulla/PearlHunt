import Foundation
import Observation

enum BookingTab: String, CaseIterable, Identifiable {
    case upcoming = "Upcoming"
    case waitlist = "Waitlist"
    case past = "Past"
    case cancelled = "Cancelled"

    var id: String { rawValue }

    var emptyTitle: String {
        switch self {
        case .upcoming: "No upcoming bookings"
        case .waitlist: "You're not on any waitlists"
        case .past: "No past bookings yet"
        case .cancelled: "No cancelled bookings"
        }
    }

    var emptyMessage: String {
        switch self {
        case .upcoming: "Activities you book will show up here."
        case .waitlist: "Join a waitlist when a time slot is full and we'll let you know if a spot opens."
        case .past: "Once you attend an activity, you can rate it and add it to your hobby log."
        case .cancelled: "Bookings you or a provider cancel will show up here."
        }
    }

    var emptyIcon: String {
        switch self {
        case .upcoming: "ticket"
        case .waitlist: "hourglass"
        case .past: "clock.arrow.circlepath"
        case .cancelled: "xmark.circle"
        }
    }
}

@MainActor
@Observable
final class MyBookingsViewModel {
    var selectedTab: BookingTab = .upcoming
    private(set) var bookings: [Booking] = []

    func load() {
        // sprint 2: load the user's bookings from firestore instead
        bookings = Booking.samples
    }

    var visibleBookings: [Booking] {
        let now = Date.now
        switch selectedTab {
        case .upcoming:
            return bookings
                .filter { $0.status == .confirmed && $0.startDate > now }
                .sorted { $0.startDate < $1.startDate }
        case .waitlist:
            return bookings
                .filter { $0.status == .waitlisted }
                .sorted { $0.startDate < $1.startDate }
        case .past:
            return bookings
                .filter { $0.status == .attended || ($0.status == .confirmed && $0.startDate <= now) }
                .sorted { $0.startDate > $1.startDate }
        case .cancelled:
            return bookings
                .filter { $0.status == .cancelled }
                .sorted { $0.startDate > $1.startDate }
        }
    }
}
