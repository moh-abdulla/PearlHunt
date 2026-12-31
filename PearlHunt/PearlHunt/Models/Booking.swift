import Foundation
import FirebaseFirestore

struct Booking: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var reference: String
    var activityId: String
    var activityTitle: String
    var activityCategory: String
    var providerName: String
    var location: String
    var userId: String
    var userName: String?
    var slotId: String
    var startDate: Date
    var endDate: Date
    var people: Int
    var totalPrice: Double
    var status: BookingStatus
    var paymentMethod: PaymentMethod
    var waitlistPosition: Int?
    var createdAt: Date
    var paymentStatus: PaymentStatus?
    var cardLast4: String?
    var paidAt: Date?
    var refundAmount: Double?
    var cancelledAt: Date?
    var confirmedAt: Date?              // when it was booked, or when it came off the waitlist
    var promotedFromWaitlist: Bool?
    var rescheduledAt: Date?
    var depositAmount: Double?          // pay at venue: the 50% paid by card when booking
    var moveResponse: MoveResponse?     // set to waiting when the provider moves the session (F2)

    var dateText: String {
        startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }
    
    var timeText: String {
        "\(startDate.time24Text)–\(endDate.time24Text)"
    }

    var peopleText: String {
        people == 1 ? "1 person" : "\(people) people"
    }

    var priceText: String {
        "BHD " + totalPrice.formatted(.number.precision(.fractionLength(0...3)))
    }

    var pricePerPerson: Double {
        totalPrice / Double(max(people, 1))
    }

    // what has actually been charged: the full price by card, or the deposit for pay at venue
    var amountPaid: Double {
        switch paymentMethod {
        case .cardSimulated: totalPrice
        case .payAtVenue: paymentStatus == .depositPaid ? (depositAmount ?? 0) : 0
        }
    }

    // the rest that's paid at the venue on the day
    var amountDueAtVenue: Double {
        paymentMethod == .payAtVenue ? max(0, totalPrice - amountPaid) : 0
    }

    var hasEnded: Bool {
        endDate <= .now
    }

    // the provider moved the session and the explorer hasn't answered yet
    var needsMoveAnswer: Bool {
        status == .confirmed && moveResponse == .waiting && startDate > .now
    }

    // the tag on the booking: a moved booking stays "confirmed" in the database,
    // so it's shown as Rescheduled here
    var statusLabel: String {
        status == .confirmed && rescheduledAt != nil ? "Rescheduled" : status.label
    }

    // the free cancellation hour counts from here
    var confirmedTime: Date {
        confirmedAt ?? createdAt
    }

    // true if this booking's time overlaps the given time
    func overlaps(start: Date, end: Date) -> Bool {
        startDate < end && start < endDate
    }

    static func makeReference() -> String {
        "PH-\(Int.random(in: 10_000...99_999))"
    }
}

enum BookingStatus: String, Codable {
    case confirmed
    case waitlisted
    case cancelled
    case attended

    var label: String {
        switch self {
        case .confirmed: "Confirmed"
        case .waitlisted: "Waitlisted"
        case .cancelled: "Cancelled"
        case .attended: "Attended"
        }
    }
}

enum PaymentMethod: String, Codable {
    case payAtVenue
    case cardSimulated

    var label: String {
        switch self {
        case .payAtVenue: "Pay at venue"
        case .cardSimulated: "Card (demo)"
        }
    }
}

enum PaymentStatus: String, Codable {
    case dueAtVenue
    case depositPaid
    case paid
    case refunded
    case partlyRefunded
    case notCharged

    var label: String {
        switch self {
        case .dueAtVenue: "Due at venue"
        case .depositPaid: "Deposit paid"
        case .paid: "Paid"
        case .refunded: "Refunded"
        case .partlyRefunded: "Partly refunded"
        case .notCharged: "Not charged"
        }
    }
}

extension Double {
    // money in bahraini dinars, e.g. BHD 15.5
    var bhdText: String {
        "BHD " + formatted(.number.precision(.fractionLength(0...3)))
    }
}

extension Date {
    // the time in 24 hour format, ex: 14:00, whatever the phone's 12/24 hour setting is
    var time24Text: String {
        Date.time24Formatter.string(from: self)
    }

    // ex: Mon 21 Dec, 14:00
    var dayAndTime24Text: String {
        "\(formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))), \(time24Text)"
    }

    private static let time24Formatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()
}
