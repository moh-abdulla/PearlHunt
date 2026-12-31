import Foundation
 
/// every Firestore collection name is here, so everyone can keep track of them.
/// add a constant for your feature's collections when you need them.
enum FirestoreCollections {
    static let friendships = "friendships"   // F8
    static let communityPosts = "communityPosts"   // F8
    static let users = "users"
    static let events = "events"                    // F10 Events
    static let badges = "badges"                    // F9 Badges
    static let userBadges = "userBadges"            // F9 Badges - user
    static let auditLogs = "auditLogs"              // F9 & F10 Audit Logs
    static let listings = "listings"                // F2 · Listing
    static let timeSlots = "timeSlots"              // F2 · ListingSlot, booked by F4
    static let listingStats = "listingStats"        // F1 · ListingStats, written only by Cloud Functions
    static let bookings = "bookings"                // F4 · Booking, read by F2
    static let bookingRequests = "bookingRequests"  // F2 · SlotBookingRequest
    static let savedActivities = "savedActivities"  // F1 · subcollection of users/{uid}
    static let reports = "reports"                  // F1 listing reports, moderated by F7 / F10
    static let waitlist = "waitlist"                // F15 · WaitlistEntry
    static let reviews = "reviews"                  // F7 · reviews/{listingID}/entries/{authorID}
    static let reviewReports = "reviewReports"      // F7 · reviewReports/{listingID}/entries/{reportID}
    static let hobbyEntries = "hobbyEntries"        // F4 · HobbyEntry
}
