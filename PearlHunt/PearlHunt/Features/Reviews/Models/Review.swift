import Foundation

struct Review: Identifiable {

    let id: UUID

    let reviewerName: String
    let initials: String

    let rating: Double
    let date: String
    let createdAt: Date

    let comment: String
    let photoData: Data?

    let canReply: Bool

    let providerReply: String?
    let isReplyEdited: Bool

    let isReviewEdited: Bool

    let contentStatus: ReviewContentStatus
    let replyStatus: ReviewContentStatus?

    let hasReported: Bool
    var canReport = true
}

enum ReviewFilter: String, CaseIterable {

    case all = "All"
    case newest = "Newest"
    case lowestRated = "Lowest rated"
    case highestRated = "Highest rated"
}

enum ReviewReportReason: String, CaseIterable, Codable {

    case spam = "Spam or advertising"
    case offensiveOrAbusive = "Offensive or abusive"
    case fake = "Fake or misleading"
    case other = "Other"
}
