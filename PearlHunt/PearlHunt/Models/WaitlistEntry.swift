import Foundation
import FirebaseFirestore

/// An explorer waiting for a spot in a full time slot. Stored at `waitlist/{id}`.
/// The first waiting entry for a slot is offered a spot when someone cancels, and has
/// 15 minutes to confirm before the offer passes to the next person.
struct WaitlistEntry: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var activityId: String
    var activityTitle: String
    var activityCategory: String
    var providerName: String
    var location: String
    var slotId: String
    var userId: String
    var userName: String
    var startDate: Date
    var endDate: Date
    var people: Int
    var pricePerPerson: Double
    var status: WaitlistStatus
    var offerExpiresAt: Date?           // set when a spot is offered
    var createdAt: Date                 // the queue is ordered by this

    /// How long an offered spot is held before it passes to the next person.
    static let offerWindow: TimeInterval = 15 * 60

    var totalPrice: Double { pricePerPerson * Double(people) }

    var peopleText: String { people == 1 ? "1 person" : "\(people) people" }

    var priceText: String {
        "BHD " + totalPrice.formatted(.number.precision(.fractionLength(0...3)))
    }

    /// An offer that is still open right now.
    var hasLiveOffer: Bool {
        status == .offered && (offerExpiresAt ?? .distantPast) > .now
    }
}

nonisolated enum WaitlistStatus: String, Codable {
    case waiting    // in the queue
    case offered    // a spot opened and is held for this explorer
    case accepted   // the explorer confirmed and now has a booking
    case declined   // the explorer tapped No thanks
    case expired    // the 15 minutes passed
    case left       // the explorer left the waitlist

    /// Still in line or holding an offer.
    var isActive: Bool { self == .waiting || self == .offered }
}
