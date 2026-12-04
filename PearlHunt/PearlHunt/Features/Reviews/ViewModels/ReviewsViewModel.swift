import Foundation
import Observation

@MainActor
@Observable
final class ReviewsViewModel {

    private(set) var reviews = Review.sampleReviews

    var selectedFilter: ReviewFilter = .all

    let activityName = "Pottery for Beginners"
    let providerName = "Clay Studio Bahrain"

    let averageRating: Double = 4.7
    let reviewCount = 32
    let replyLimit = 300

    // MARK: - Review Filtering

    var filteredReviews: [Review] {

        switch selectedFilter {

        case .all:
            return reviews

        case .newest:
            return reviews.sorted {
                $0.day > $1.day
            }

        case .lowestRated:
            return reviews.sorted {
                $0.rating < $1.rating
            }

        case .highestRated:
            return reviews.sorted {
                $0.rating > $1.rating
            }
        }
    }

    // MARK: - Find Review

    func review(withID id: UUID) -> Review? {

        reviews.first {
            $0.id == id
        }
    }

    // MARK: - Reply Validation

    func isValidReply(_ reply: String) -> Bool {

        let cleanReply = reply.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return !cleanReply.isEmpty
            && reply.count <= replyLimit
    }

    // MARK: - Post or Edit Reply

    @discardableResult
    func postReply(
        reviewID: UUID,
        reply: String
    ) -> Bool {

        guard isValidReply(reply) else {
            return false
        }

        guard let index = reviews.firstIndex(
            where: { $0.id == reviewID }
        ) else {
            return false
        }

        guard reviews[index].canReply,
              reviews[index].reportReason == nil else {
            return false
        }

        reviews[index].providerReply =
            reply.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        return true
    }

    // MARK: - Delete Reply

    @discardableResult
    func deleteReply(reviewID: UUID) -> Bool {

        guard let index = reviews.firstIndex(
            where: { $0.id == reviewID }
        ) else {
            return false
        }

        guard reviews[index].providerReply != nil,
              reviews[index].reportReason == nil else {
            return false
        }

        reviews[index].providerReply = nil

        return true
    }

    // MARK: - Submit Report

    @discardableResult
    func submitReport(
        reviewID: UUID,
        reason: ReviewReportReason
    ) -> Bool {

        guard let index = reviews.firstIndex(
            where: { $0.id == reviewID }
        ) else {
            return false
        }

        guard reviews[index].reportReason == nil else {
            return false
        }

        reviews[index].reportReason = reason

        return true
    }

    // MARK: - Cancel Report

    @discardableResult
    func cancelReport(reviewID: UUID) -> Bool {

        guard let index = reviews.firstIndex(
            where: { $0.id == reviewID }
        ) else {
            return false
        }

        guard reviews[index].reportReason != nil else {
            return false
        }

        reviews[index].reportReason = nil

        return true
    }
}
