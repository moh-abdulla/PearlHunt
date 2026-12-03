
import Foundation
import Observation

@MainActor
@Observable
final class ReviewsViewModel {

    private(set) var reviews = F7Review.sampleReviews

    var selectedFilter: F7ReviewFilter = .all

    let activityName = "Pottery for Beginners"
    let providerName = "Clay Studio Bahrain"

    let averageRating: Double = 4.7
    let reviewCount = 32
    let replyLimit = 300

    var filteredReviews: [F7Review] {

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
        }
    }

    func review(withID id: UUID) -> F7Review? {

        reviews.first {
            $0.id == id
        }
    }

    func isValidReply(_ reply: String) -> Bool {

        let cleanReply = reply.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return !cleanReply.isEmpty
            && reply.count <= replyLimit
    }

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

        guard reviews[index].canReply else {
            return false
        }

        reviews[index].providerReply =
            reply.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

        return true
    }
}
