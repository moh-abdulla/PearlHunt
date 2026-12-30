import Foundation

// pearlhunt's cancellation rules, in one place so every screen shows the same thing:
// 1. for 1 hour after booking: free, full refund (only if the activity is at least 24 hours away)
// 2. after that, until 48 hours (2 days) before the start: 50% refund
// 3. in the last 2 days: no cancelling or rescheduling, and no refund if you don't show up
// the hour counts from when the booking was confirmed, so someone who comes off the waitlist gets it too
enum CancellationPolicy {
    static let gracePeriod: TimeInterval = 60 * 60
    static let graceMinimumNotice: TimeInterval = 24 * 60 * 60
    static let cutoff: TimeInterval = 48 * 60 * 60
    static let lateRefundRate = 0.5

    enum Outcome {
        case fullRefund
        case partialRefund
        case notAllowed
    }

    // one step of the policy, ex: "50% refund · until Fri 2 Jan, 14:00"
    struct Step: Identifiable, Hashable {
        let outcome: Outcome
        let title: String
        let when: String
        var id: String { title }
    }

    // the policy without dates, for My bookings
    static let generalSteps: [Step] = [
        Step(outcome: .fullRefund, title: "Full refund", when: "First hour after booking"),
        Step(outcome: .partialRefund, title: "50% refund", when: "Until 2 days before"),
        Step(outcome: .notAllowed, title: "No refund", when: "Last 2 days")
    ]

    static let generalNote = "No refund if you don't show up. The free hour only counts if you book at least 24 hours before the start."

    static let noShowNote = "No refund if you don't show up."

    // the policy with the real dates, for an activity starting at `start` that is booked at `confirmed`
    static func steps(start: Date, confirmedAt confirmed: Date) -> [Step] {
        let grace = graceEnd(start: start, confirmed: confirmed)
        let deadline = start.addingTimeInterval(-cutoff)

        // booked less than 24 hours before = no free hour and already past the 2 day limit
        guard grace != nil || deadline > confirmed else {
            return [Step(outcome: .notAllowed, title: "Can't be cancelled", when: "Starts in under 24 hours")]
        }

        var steps: [Step] = []
        if let grace {
            steps.append(Step(outcome: .fullRefund, title: "Full refund", when: "Until \(dateText(grace))"))
        }
        if deadline > (grace ?? confirmed) {
            steps.append(Step(outcome: .partialRefund, title: "50% refund", when: "Until \(dateText(deadline))"))
        }
        steps.append(Step(outcome: .notAllowed, title: "No refund", when: "From \(dateText(max(deadline, grace ?? deadline)))"))
        return steps
    }

    static func steps(for booking: Booking) -> [Step] {
        steps(start: booking.startDate, confirmedAt: booking.confirmedTime)
    }

    static func outcome(for booking: Booking, at now: Date = .now) -> Outcome {
        if let graceEnd = graceEnd(for: booking), now <= graceEnd {
            return .fullRefund
        }
        if now < cancelDeadline(for: booking) {
            return .partialRefund
        }
        return .notAllowed
    }

    static func canCancel(_ booking: Booking, at now: Date = .now) -> Bool {
        booking.status == .confirmed && outcome(for: booking, at: now) != .notAllowed
    }

    // rescheduling has the same deadline, up to 2 days before the start
    static func canReschedule(_ booking: Booking, at now: Date = .now) -> Bool {
        booking.status == .confirmed && now < cancelDeadline(for: booking)
    }

    // free cancellation ends 1 hour after confirming, or 24 hours before the start if that's sooner.
    // nil when there's no free hour at all
    static func graceEnd(start: Date, confirmed: Date) -> Date? {
        let end = min(confirmed.addingTimeInterval(gracePeriod),
                      start.addingTimeInterval(-graceMinimumNotice))
        return end > confirmed ? end : nil
    }

    static func graceEnd(for booking: Booking) -> Date? {
        graceEnd(start: booking.startDate, confirmed: booking.confirmedTime)
    }

    static func cancelDeadline(for booking: Booking) -> Date {
        booking.startDate.addingTimeInterval(-cutoff)
    }

    // pay at venue never gets a refund because nothing was paid
    static func refundAmount(for booking: Booking, at now: Date = .now) -> Double {
        guard booking.paymentMethod == .cardSimulated else { return 0 }
        switch outcome(for: booking, at: now) {
        case .fullRefund: return booking.totalPrice
        case .partialRefund: return booking.totalPrice * lateRefundRate
        case .notAllowed: return 0
        }
    }

    static func paymentStatusAfterCancelling(_ booking: Booking, at now: Date = .now) -> PaymentStatus {
        guard booking.paymentMethod == .cardSimulated else { return .notCharged }
        return outcome(for: booking, at: now) == .fullRefund ? .refunded : .partlyRefunded
    }

    // shown in the cancel popup
    static func cancelMessage(for booking: Booking, at now: Date = .now) -> String {
        guard booking.paymentMethod == .cardSimulated else {
            return "You chose pay at venue, so nothing was charged and there's nothing to refund."
        }
        let refund = refundAmount(for: booking, at: now).bhdText
        switch outcome(for: booking, at: now) {
        case .fullRefund: return "You're still in your free hour, so you'll get all \(refund) back."
        case .partialRefund: return "Your free hour has passed, so you'll get half back: \(refund)."
        case .notAllowed: return "It starts in less than 2 days, so it can't be cancelled."
        }
    }

    // ex: "today, 13:05", "tomorrow, 09:00" or "Fri 2 Jan, 14:00"
    private static func dateText(_ date: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) { return "today, \(date.time24Text)" }
        if calendar.isDateInTomorrow(date) { return "tomorrow, \(date.time24Text)" }
        return date.dayAndTime24Text
    }
}
