import Foundation

// pearlhunt's cancellation rules, in one place so every screen shows the same thing:
// 1. within 1 hour of booking: free, full refund (only if the activity is at least 24 hours away)
// 2. after that, until 48 hours before the start: 50% refund
// 3. in the last 48 hours: no cancelling or rescheduling
// the hour counts from when the booking was confirmed, so someone who comes off the waitlist gets it too
enum CancellationPolicy {
    static let gracePeriod: TimeInterval = 60 * 60
    static let graceMinimumNotice: TimeInterval = 24 * 60 * 60
    static let cutoff: TimeInterval = 48 * 60 * 60
    static let lateRefundRate = 0.5

    static let summaryText = "Free cancellation for 1 hour after booking, if the activity is at least 24 hours away. After that, 50% refund until 48 hours before the start. No cancellations in the last 48 hours."

    enum Outcome {
        case fullRefund
        case partialRefund
        case notAllowed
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

    // rescheduling has the same deadline: up to 48 hours before the start
    static func canReschedule(_ booking: Booking, at now: Date = .now) -> Bool {
        booking.status == .confirmed && now < cancelDeadline(for: booking)
    }

    // free cancellation ends 1 hour after confirming, or 24 hours before the start if that's sooner.
    // nil when there's no free window at all
    static func graceEnd(for booking: Booking) -> Date? {
        let confirmed = booking.confirmedTime
        let end = min(confirmed.addingTimeInterval(gracePeriod),
                      booking.startDate.addingTimeInterval(-graceMinimumNotice))
        return end > confirmed ? end : nil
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
            return "You chose pay at venue, so nothing has been charged."
        }
        let refund = refundAmount(for: booking, at: now).bhdText
        switch outcome(for: booking, at: now) {
        case .fullRefund: return "You're within the free cancellation window, so you'll get the full \(refund) back."
        case .partialRefund: return "The free cancellation window has passed, so you'll get \(refund) back (50%)."
        case .notAllowed: return "This booking starts in less than 48 hours, so it can't be cancelled."
        }
    }

    // the exact deadlines for one booking, shown on the receipt
    static func lines(for booking: Booking) -> [String] {
        let deadline = cancelDeadline(for: booking)
        let grace = graceEnd(for: booking)

        if grace == nil && deadline <= booking.confirmedTime {
            return ["This booking can't be cancelled because it was confirmed less than 24 hours before the start."]
        }

        var lines: [String] = []
        if let grace {
            lines.append("Free cancellation until \(format(grace)).")
        }
        if deadline > (grace ?? booking.confirmedTime) {
            lines.append(booking.paymentMethod == .cardSimulated
                         ? "50% refund if you cancel before \(format(deadline))."
                         : "You can cancel until \(format(deadline)).")
        }
        lines.append("No cancellations after \(format(max(deadline, grace ?? deadline))).")
        return lines
    }

    private static func format(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())
    }
}
