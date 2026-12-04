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
    var slotId: String
    var startDate: Date
    var endDate: Date
    var people: Int
    var totalPrice: Double
    var status: BookingStatus
    var paymentMethod: PaymentMethod
    var waitlistPosition: Int?
    var createdAt: Date

    var dateText: String {
        startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    var timeText: String {
        let start = startDate.formatted(date: .omitted, time: .shortened)
        let end = endDate.formatted(date: .omitted, time: .shortened)
        return "\(start) – \(end)"
    }

    var peopleText: String {
        people == 1 ? "1 person" : "\(people) people"
    }

    var priceText: String {
        "BHD " + totalPrice.formatted(.number.precision(.fractionLength(0...3)))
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
        case .cardSimulated: "Card (simulated)"
        }
    }
}
