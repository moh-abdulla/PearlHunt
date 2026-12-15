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

    var pricePerPerson: Double {
        totalPrice / Double(max(people, 1))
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
    case paid
    case refunded
    case partlyRefunded
    case notCharged

    var label: String {
        switch self {
        case .dueAtVenue: "Due at venue"
        case .paid: "Paid"
        case .refunded: "Refunded"
        case .partlyRefunded: "Partly refunded"
        case .notCharged: "Not charged"
        }
    }
}

extension Double {
    // money thats in bh dinars
    var bhdText: String {
        "BHD " + formatted(.number.precision(.fractionLength(0...3)))
    }
}

// this is just sample data until we get bookings come from firestore
extension Booking {
    static var samples: [Booking] {
        [
            sample(title: "Pottery for Beginners", category: "Pottery", provider: "Clay Studio Bahrain",
                   location: "Clay Studio, A'Ali", days: 3, hour: 13, length: 2, people: 2, price: 15,
                   status: .confirmed, reference: "PH-48213"),
            sample(title: "Sunset Kayak Tour", category: "Water sports", provider: "Gulf Paddle Co.",
                   location: "Tubli Bay Marina", days: 9, hour: 17, length: 2.5, people: 1, price: 20,
                   status: .confirmed, reference: "PH-48377"),
            sample(title: "Glaze & Paint Night", category: "Arts & crafts", provider: "Clay Studio Bahrain",
                   location: "Clay Studio, A'Ali", days: 5, hour: 16, length: 2, people: 2, price: 12,
                   status: .waitlisted, reference: "PH-48402", waitlistPosition: 2),
            sample(title: "Arabic Calligraphy Basics", category: "Arts & crafts", provider: "Al Riwaq Studio",
                   location: "Al Riwaq Gallery, Adliya", days: -14, hour: 10, length: 2, people: 1, price: 12,
                   status: .attended, reference: "PH-47710"),
            sample(title: "Bahraini Cooking Class", category: "Cooking", provider: "Saffron Kitchen",
                   location: "Saffron Kitchen, Adliya", days: -30, hour: 18, length: 3, people: 2, price: 18,
                   status: .attended, reference: "PH-47302"),
            sample(title: "Intro to Pearl Diving", category: "Water sports", provider: "Blue Reef Divers",
                   location: "Muharraq Pearling Path", days: -20, hour: 8, length: 4, people: 1, price: 35,
                   status: .cancelled, reference: "PH-47555")
        ]
    }

    private static func sample(title: String, category: String, provider: String, location: String,
                               days: Int, hour: Int, length: Double, people: Int, price: Double,
                               status: BookingStatus, reference: String, waitlistPosition: Int? = nil) -> Booking {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: days, to: calendar.startOfDay(for: .now)) ?? .now
        let start = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
        let end = start.addingTimeInterval(length * 3600)

        return Booking(
            id: reference,
            reference: reference,
            activityId: title.lowercased().replacingOccurrences(of: " ", with: "-"),
            activityTitle: title,
            activityCategory: category,
            providerName: provider,
            location: location,
            userId: "sample-user",
            slotId: "\(reference)-slot",
            startDate: start,
            endDate: end,
            people: people,
            totalPrice: price * Double(people),
            status: status,
            paymentMethod: .payAtVenue,
            waitlistPosition: waitlistPosition,
            createdAt: .now
        )
    }
}
