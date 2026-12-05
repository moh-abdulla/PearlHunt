import Foundation

/// Every Firestore collection name lives here, so nobody mistypes one.
/// Add a constant for your feature's collections when you need them.
enum FirestoreCollections {
    static let users = "users"
    static let listings = "listings"                // F2 · Listing
    static let timeSlots = "timeSlots"              // F2 · ListingSlot, booked by F4
    static let bookings = "bookings"                // F4 · Booking, read by F2
    static let bookingRequests = "bookingRequests"  // F2 · SlotBookingRequest
}
