import Foundation

// pearlhunt's cancellation rules, in one place so every screen shows the same thing:
// 1. for 1 hour after booking: free, full refund (only if the activity is at least 24 hours away)
// 2. after that, until 48 hours (2 days) before the start: 50% refund
// 3. in the last 2 days: no cancelling or rescheduling, and no refund if you don't show up
// pay at venue takes a 50% deposit by card, and the refunds above are of that deposit,
// so someone who doesn't show up still leaves the provider with something for the empty spot
// the hour counts from when the booking was confirmed, so someone who comes off the waitlist gets it too
// if the provider moves the session, it's a full refund (or a free move) until the explorer answers
enum CancellationPolicy {
    static let gracePeriod: TimeInterval = 60 * 60
    static let graceMinimumNotice: TimeInterval = 24 * 60 * 60
    static let cutoff: TimeInterval = 48 * 60 * 60
    static let lateRefundRate = 0.5
    static let depositRate = 0.5

    // 50% of the total, rounded to fils
    static func deposit(for total: Double) -> Double {
        (total * depositRate * 1000).rounded() / 1000
    }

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

    static let generalNote = "For pay at venue, this is for the 50% deposit. No refund if you don't show up, and no free hour if you book less than 24 hours before."

    static let noShowNote = "No refund if you don't show up."

    static let depositNote = "This is for your 50% deposit. If you don't show up, the provider keeps it."

    // the line under the policy, depending on how they pay
    static func note(for method: PaymentMethod) -> String {
        method == .payAtVenue ? depositNote : noShowNote
    }

    static func note(for booking: Booking) -> String {
        if booking.paymentMethod == .payAtVenue && booking.amountPaid == 0 {
            return "Nothing was paid in advance, so there's nothing to refund."
        }
        return note(for: booking.paymentMethod)
    }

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
        if booking.needsMoveAnswer {
            return [Step(outcome: .fullRefund, title: "Full refund", when: "The provider moved this session")]
        }
        return steps(start: booking.startDate, confirmedAt: booking.confirmedTime)
    }

    static func outcome(for booking: Booking, at now: Date = .now) -> Outcome {
        if booking.needsMoveAnswer { return .fullRefund }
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

    // rescheduling has the same deadline, up to 2 days before the start, unless the provider moved the session
    static func canReschedule(_ booking: Booking, at now: Date = .now) -> Bool {
        booking.status == .confirmed && (now < cancelDeadline(for: booking) || booking.needsMoveAnswer)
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

    // the refund is of what was paid: the full price by card, or the deposit for pay at venue
    static func refundAmount(for booking: Booking, at now: Date = .now) -> Double {
        let paid = booking.amountPaid
        switch outcome(for: booking, at: now) {
        case .fullRefund: return paid
        case .partialRefund: return (paid * lateRefundRate * 1000).rounded() / 1000
        case .notAllowed: return 0
        }
    }

    static func paymentStatusAfterCancelling(_ booking: Booking, at now: Date = .now) -> PaymentStatus {
        guard booking.amountPaid > 0 else { return .notCharged }
        return outcome(for: booking, at: now) == .fullRefund ? .refunded : .partlyRefunded
    }

    // shown in the cancel popup
    static func cancelMessage(for booking: Booking, at now: Date = .now) -> String {
        guard booking.amountPaid > 0 else {
            return "Nothing was paid in advance, so there's nothing to refund."
        }
        let refund = refundAmount(for: booking, at: now).bhdText
        let what = booking.paymentMethod == .payAtVenue ? "your deposit" : "it"
        if booking.needsMoveAnswer {
            return "The provider moved this session, so you'll get all of \(what) back: \(refund)."
        }
        switch outcome(for: booking, at: now) {
        case .fullRefund: return "You're still in your free hour, so you'll get all of \(what) back: \(refund)."
        case .partialRefund: return "Your free hour has passed, so you'll get half of \(what) back: \(refund)."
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
