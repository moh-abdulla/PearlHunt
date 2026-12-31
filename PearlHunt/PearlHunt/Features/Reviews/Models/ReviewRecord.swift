import Foundation

// MARK: - Activity Listing

struct ReviewListing: Identifiable, Codable {

    let id: String
    let providerID: String
    let title: String
    let providerName: String
    // the saved review count on the listing, so the Reviews tab can open on one that has reviews
    var reviewCount: Int?
}

// MARK: - Current User

struct ReviewActor {

    let id: String
    let name: String
    let role: UserRole
}

// MARK: - Activity Review

struct ActivityReview: Identifiable, Codable {

    let id: UUID
    let listingID: String

    let authorID: String
    let authorName: String

    var rating: Double
    var comment: String
    var photoData: Data? = nil
    static let maxPhotoBytes = 400_000

    let createdAt: Date
    var editedAt: Date? = nil

    var reply: ProviderReviewReply? = nil

    var commentRemoved = false
    var ratingRemoved = false
    var isDeleted = false
}

// MARK: - Provider Reply

struct ProviderReviewReply: Identifiable, Codable {

    let id: UUID
    let authorID: String

    var text: String

    let createdAt: Date
    var editedAt: Date? = nil

    var isRemoved = false
}

// MARK: - Report Target

enum ReviewContentTarget: Hashable, Codable {

    case review(UUID)
    case reply(UUID)
}

// MARK: - Report State

enum ReviewReportState: String, Codable {

    case active
    case cancelled
    case dismissed
    case upheld
}

// MARK: - Report

struct ReviewReport: Identifiable, Codable {

    let id: UUID

    let target: ReviewContentTarget

    let reporterID: String
    let reason: ReviewReportReason
    let createdAt: Date

    var state: ReviewReportState = .active
}

// MARK: - Content Status

enum ReviewContentStatus {

    case visible
    case underReview
    case removed
}

// MARK: - Moderation Decision

enum ReviewModerationDecision {

    case restore
    case removeContent
    case removeReviewAndRating
}

// MARK: - Admin Moderation Queue

/// A review (and possibly its provider reply) with active reports, shown in the Admin Reports tab.
struct ReportedReview: Identifiable {

    var id: UUID { review.id }

    var review: ActivityReview
    let listingTitle: String

    var reviewReportCount: Int
    var replyReportCount: Int

    var reasons: [ReviewContentTarget: [ReviewReportReason]]

    var isEmpty: Bool { reviewReportCount == 0 && replyReportCount == 0 }
}
