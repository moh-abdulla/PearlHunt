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
        case .waitlist: "Join a waitlist when a time slot is full and you'll get the spot automatically if one opens."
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
    private(set) var isLoading = false
    var errorMessage: String?

    // bookings already turned into hobby log entries (F4), so Add to log shows as done
    private(set) var loggedBookingIds: Set<String> = []

    private let service = BookingService()

    func load(userId: String?) async {
        guard let userId else {
            bookings = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        do {
            var loaded = try await service.fetchBookings(userId: userId)
            // work out each waitlist place from who joined before you
            for index in loaded.indices where loaded[index].status == .waitlisted && loaded[index].startDate > .now {
                loaded[index].waitlistPosition = try? await service.waitlistPosition(of: loaded[index])
            }
            bookings = loaded
            loggedBookingIds = (try? await HobbyLogService().loggedBookingIds(userId: userId)) ?? []
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // checks the cancellation policy first, then cancels and saves the refund
    func cancel(_ booking: Booking) async {
        errorMessage = nil
        guard CancellationPolicy.canCancel(booking) else {
            errorMessage = "This booking starts in less than 2 days, so it can't be cancelled."
            return
        }
        let now = Date.now
        let refund = CancellationPolicy.refundAmount(for: booking, at: now)
        let paymentStatus = CancellationPolicy.paymentStatusAfterCancelling(booking, at: now)

        do {
            try await service.cancelBooking(booking, refund: refund, paymentStatus: paymentStatus)
            if let index = bookings.firstIndex(where: { $0.id == booking.id }) {
                bookings[index].status = .cancelled
                bookings[index].refundAmount = refund
                bookings[index].paymentStatus = paymentStatus
                bookings[index].cancelledAt = now
            }
        } catch {
            errorMessage = "Couldn't cancel the booking. \(error.localizedDescription)"
        }
    }

    // keeps the booking at the time the provider moved it to
    func acceptMovedTime(_ booking: Booking) async {
        errorMessage = nil
        do {
            try await service.acceptMovedTime(booking)
            if let index = bookings.firstIndex(where: { $0.id == booking.id }) {
                bookings[index].moveResponse = .confirmed
            }
        } catch {
            errorMessage = "Couldn't save your answer. \(error.localizedDescription)"
        }
    }

    func leaveWaitlist(_ booking: Booking) async {
        errorMessage = nil
        do {
            try await service.leaveWaitlist(booking)
            bookings.removeAll { $0.id == booking.id }
        } catch {
            errorMessage = "Couldn't leave the waitlist. \(error.localizedDescription)"
        }
    }

    func markLogged(_ booking: Booking) {
        if let id = booking.id {
            loggedBookingIds.insert(id)
        }
    }

    // swaps in the booking after it's been moved to a new time
    func replace(_ booking: Booking) {
        if let index = bookings.firstIndex(where: { $0.id == booking.id }) {
            bookings[index] = booking
        }
    }

    // bookings that came off the waitlist in the last day, for the "good news" banner
    var recentlyPromoted: [Booking] {
        let dayAgo = Date.now.addingTimeInterval(-24 * 60 * 60)
        return bookings.filter {
            $0.promotedFromWaitlist == true && $0.status == .confirmed && ($0.confirmedAt ?? .distantPast) > dayAgo
        }
    }

    var visibleBookings: [Booking] {
        let now = Date.now
        switch selectedTab {
        case .upcoming:
            return bookings
                .filter { $0.status == .confirmed && $0.endDate > now }
                .sorted { $0.startDate < $1.startDate }
        case .waitlist:
            // once the time has started there's no spot left to wait for
            return bookings
                .filter { $0.status == .waitlisted && $0.startDate > now }
                .sorted { $0.startDate < $1.startDate }
        case .past:
            return bookings
                .filter { $0.status == .attended || ($0.status == .confirmed && $0.endDate <= now) }
                .sorted { $0.startDate > $1.startDate }
        case .cancelled:
            return bookings
                .filter { $0.status == .cancelled }
                .sorted { $0.startDate > $1.startDate }
        }
    }
}
