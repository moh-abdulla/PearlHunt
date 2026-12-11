import Foundation

/// Every Firestore collection name is here
/// constants for each feature's collections when they're needed.
enum FirestoreCollections {
    static let users = "users"
    static let listings = "listings"                // F2 - Listing
    static let timeSlots = "timeSlots"              // F2 - ListingSlot, booked by F4
    static let bookings = "bookings"                // F4 - Booking, read by F2
    static let bookingRequests = "bookingRequests"  // F2 - SlotBookingRequest
}
