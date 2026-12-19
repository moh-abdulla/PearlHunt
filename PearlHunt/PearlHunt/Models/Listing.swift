import Foundation
import FirebaseFirestore

/// An activity created by a provider (F2). Stored in Firestore at `listings/{id}`.
/// Approved listings are what Explorers see in Discover and on the Map (F1),
/// and what Booking (F4) books against. Admins (F10) change `status`.
struct Listing: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var providerId: String
    var providerName: String
    var title: String
    var category: String
    var description: String
    var pricePerPerson: Double          // BHD
    var maxGroupSize: Int
    var locationName: String            // e.g. "Clay Studio, A'Ali"
    var latitude: Double
    var longitude: Double
    var photoURLs: [String]             // Cloudinary URLs, up to 6
    var status: ListingStatus
    var adminNote: String?              // reason given by the admin when rejected
    var fixItems: [ListingFixItem]?     // what the admin asked the provider to fix
    var reviewedAt: Date?
    var bookingCount: Int
    var rating: Double
    var reviewCount: Int
    var createdAt: Date
    var submittedAt: Date

    // Extra details shown to Explorers (F1). Optional so older listings still decode.
    var difficulty: String?             // "Beginner", "Intermediate" or "Advanced"
    var durationMinutes: Int?
    var setting: String?                // "Indoor", "Outdoor" or "Family friendly"
    var providerBio: String?

    var categoryKind: ActivityCategory { ActivityCategory.from(category) }

    var priceText: String {
        "BHD " + pricePerPerson.formatted(.number.precision(.fractionLength(0...3)))
    }

    /// "4.7", or "New" while the listing has no reviews yet.
    var ratingText: String {
        reviewCount == 0 ? "New" : rating.formatted(.number.precision(.fractionLength(1)))
    }

    /// "4.7 (12)", or "New" while the listing has no reviews yet.
    var ratingWithCountText: String {
        reviewCount == 0 ? "New" : "\(ratingText) (\(reviewCount))"
    }

    /// Replaces the saved rating with the live one from the listing's F7 reviews.
    mutating func apply(_ live: ListingRating) {
        rating = live.average
        reviewCount = live.count
    }
}

nonisolated enum ListingStatus: String, Codable, CaseIterable {
    case pending
    case approved
    case rejected
    case archived

    var label: String {
        switch self {
        case .pending: "Pending"
        case .approved: "Approved"
        case .rejected: "Rejected"
        case .archived: "Archived"
        }
    }
}

/// One thing the admin asked to change before a listing can be approved.
struct ListingFixItem: Codable, Hashable, Identifiable {
    enum Kind: String, Codable {
        case safety, photo, details
    }

    var id: String = UUID().uuidString
    var title: String
    var detail: String
    var kind: Kind
    var isDone: Bool
}
