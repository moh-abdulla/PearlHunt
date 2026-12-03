
import Foundation

struct F7Review: Identifiable {

    let id = UUID()

    let reviewerName: String
    let initials: String
    let rating: Int
    let date: String
    let day: Int
    let comment: String

    var canReply: Bool = false
    var providerReply: String? = nil
}

enum F7ReviewFilter: String, CaseIterable {

    case all = "All"
    case newest = "Newest"
    case lowestRated = "Lowest rated"
}

extension F7Review {

    static let sampleReviews: [F7Review] = [

        F7Review(
            reviewerName: "Maryam S.",
            initials: "MS",
            rating: 5,
            date: "24 Oct",
            day: 24,
            comment: "Loved it! The instructor explained everything clearly and the studio is beautiful."
        ),

        F7Review(
            reviewerName: "Noor A.",
            initials: "NA",
            rating: 3,
            date: "18 Oct",
            day: 18,
            comment: "Fun session, but it ran 20 minutes late.",
            canReply: true
        ),

        F7Review(
            reviewerName: "Yusuf H.",
            initials: "YH",
            rating: 4,
            date: "20 Oct",
            day: 20,
            comment: "Great for beginners. Book the morning slot — it gets busy later."
        )
    ]
}
