import Foundation
import FirebaseFirestore

/// A bookable date and time for a listing, with a capacity. Stored at `timeSlots/{id}`.
/// The field names match the TimeSlot model in Booking (F4), so explorers can book
/// the slots that providers publish here.
struct ListingSlot: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var activityId: String              // the Listing id
    var activityTitle: String
    var providerId: String
    var startDate: Date
    var endDate: Date
    var capacity: Int
    var bookedCount: Int
    var waitlistCount: Int

    var spotsLeft: Int { max(0, capacity - bookedCount) }
    var isFull: Bool { spotsLeft == 0 }

    /// 0...1, used for the capacity bar.
    var fillRatio: Double {
        guard capacity > 0 else { return 0 }
        return min(1, Double(bookedCount) / Double(capacity))
    }
}

/// A booking made by an explorer for one slot. Stored at `bookings/{id}` by Booking (F4).
/// All of F4's fields are included so both features read and write the same documents.
struct SlotBooking: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var reference: String               // e.g. "PH-48213", also encoded in the booking QR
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
    var status: String                  // F4 BookingStatus raw value: confirmed, waitlisted, cancelled, attended
    var paymentMethod: String
    var waitlistPosition: Int?
    var createdAt: Date
    var moveResponse: MoveResponse?     // set when the provider moves the session to a new time
    var rescheduledAt: Date? = nil      // set when the explorer moves the booking to another slot (F15)

    var isAttended: Bool { status == "attended" }
    var isActive: Bool { status == "confirmed" || status == "attended" }

    var displayName: String { userName ?? "Explorer" }

    var spotsText: String { people == 1 ? "1 spot" : "\(people) spots" }

    var initials: String {
        displayName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}

/// How a booked explorer answered after the provider moved a session.
nonisolated enum MoveResponse: String, Codable {
    case waiting
    case confirmed
    case cancelled
}

/// An explorer asking to join a slot that needs the provider's approval.
/// Stored at `bookingRequests/{id}`.
struct SlotBookingRequest: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var activityId: String
    var slotId: String
    var userId: String
    var userName: String
    var people: Int
    var status: Status
    var createdAt: Date

    enum Status: String, Codable {
        case pending, accepted, declined
    }

    var spotsText: String { people == 1 ? "1 spot" : "\(people) spots" }

    var initials: String {
        userName.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }
}
