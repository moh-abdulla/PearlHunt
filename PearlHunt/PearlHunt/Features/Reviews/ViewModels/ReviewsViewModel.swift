import Foundation
import Observation

@MainActor
@Observable
final class ReviewsViewModel {

    private var store: ReviewsStore
    private var actor: ReviewActor?

    var selectedFilter: ReviewFilter = .all
    var selectedListingID: String?

    init(
        store: ReviewsStore? = nil,
        actor: ReviewActor? = nil
    ) {

        self.store = store ?? ReviewsStore()
        self.actor = actor
    }

    // MARK: - Configuration

    func configure(
        store: ReviewsStore,
        actor: ReviewActor?
    ) {

        if self.actor?.id != actor?.id {

            selectedListingID = nil
            selectedFilter = .all
        }

        self.store = store
        self.actor = actor
    }

    var loadingKey: String {
        (actor?.id ?? "") + ":" + (selectedListing?.id ?? "")
    }
    var isBusy: Bool { store.isLoading || store.isSaving }
    var storageError: String? { store.storageError }

    func refreshSelectedListing() async {
        guard let actor, let listing = selectedListing else { return }
        await store.refresh(listing: listing, actor: actor)
    }

    // MARK: - Provider Listings

    var myListings: [ReviewListing] {

        guard let actor,
              actor.role == .provider else {

            return []
        }

        return store.listings(
            for: actor.id
        )
    }

    var selectedListing: ReviewListing? {

        // until one is picked, open on the listing with the most reviews instead of an empty one
        myListings.first {
            $0.id == selectedListingID
        } ?? myListings.max {
            ($0.reviewCount ?? 0) < ($1.reviewCount ?? 0)
        }
    }

    func selectListing(_ id: String) {

        guard myListings.contains(
            where: { $0.id == id }
        ) else {
            return
        }

        selectedListingID = id
        selectedFilter = .all
    }

    // MARK: - Listing Information

    var activityName: String {

        selectedListing?.title ?? ""
    }

    var providerName: String {

        selectedListing?.providerName ?? ""
    }

    var averageRating: Double? {

        guard let listing = selectedListing else {
            return nil
        }

        return store.ratingSummary(
            for: listing.id
        ).average
    }

    var reviewCount: Int {

        guard let listing = selectedListing else {
            return 0
        }

        return store.ratingSummary(
            for: listing.id
        ).count
    }

    var replyLimit: Int {

        store.textLimit
    }

    // MARK: - Review Data

    var reviews: [Review] {

        guard let listing = selectedListing,
              let actor else {

            return []
        }

        return store.reviews(
            for: listing.id
        )
        .filter {
            !$0.ratingRemoved
        }
        .map { record in

            let target =
                ReviewContentTarget.review(record.id)

            let status =
                store.status(of: target)

            let replyStatus = record.reply.map {
                store.status(of: .reply($0.id))
            }

            let visibleReply =
                status == .visible
                && replyStatus == .visible

            let initials = record.authorName
                .split(separator: " ")
                .prefix(2)
                .compactMap { $0.first }
                .map { String($0) }
                .joined()
                .uppercased()

            return Review(
                id: record.id,

                reviewerName: record.authorName,

                initials: initials,

                rating: record.rating,

                date: record.createdAt.formatted(
                    .dateTime.day().month(.abbreviated)
                ),

                createdAt: record.createdAt,

                comment: status == .visible
                    ? record.comment
                    : "",

                photoData: status == .visible
                    ? record.photoData
                    : nil,

                canReply:
                    status == .visible
                    && listing.providerID == actor.id
                    && (
                        record.reply == nil
                        || replyStatus == .visible
                    ),

                providerReply: visibleReply
                    ? record.reply?.text
                    : nil,

                isReplyEdited:
                    record.reply?.editedAt != nil,

                isReviewEdited:
                    record.editedAt != nil,

                contentStatus: status,

                replyStatus: replyStatus,

                hasReported: store.hasReported(
                    target,
                    actorID: actor.id
                ),

                canReport: !store.wasReportDecided(
                    target,
                    actorID: actor.id
                )
            )
        }
    }

    // MARK: - Filters

    var filteredReviews: [Review] {

        switch selectedFilter {

        case .all:

            return reviews

        case .newest:

            return reviews.sorted {
                $0.createdAt > $1.createdAt
            }

        case .lowestRated:

            return reviews.sorted {

                if $0.rating == $1.rating {
                    return $0.createdAt > $1.createdAt
                }

                return $0.rating < $1.rating
            }

        case .highestRated:

            return reviews.sorted {

                if $0.rating == $1.rating {
                    return $0.createdAt > $1.createdAt
                }

                return $0.rating > $1.rating
            }
        }
    }

    func review(withID id: UUID) -> Review? {

        reviews.first {
            $0.id == id
        }
    }

    // MARK: - Reply Validation

    func isValidReply(_ reply: String) -> Bool {

        let text = reply.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return !text.isEmpty
            && text.count <= replyLimit
    }

    // MARK: - Reply Actions

    @discardableResult
    func postReply(
        reviewID: UUID,
        reply: String
    ) async -> Bool {

        guard let actor,
              review(withID: reviewID) != nil else {
            return false
        }

        return await store.saveProviderReply(
            reviewID: reviewID,
            actor: actor,
            text: reply
        )
    }

    @discardableResult
    func deleteReply(
        reviewID: UUID
    ) async -> Bool {

        guard let actor,
              review(withID: reviewID) != nil else {
            return false
        }

        return await store.removeProviderReply(
            reviewID: reviewID,
            actor: actor
        )
    }

    // MARK: - Report Actions

    @discardableResult
    func submitReport(
        reviewID: UUID,
        reason: ReviewReportReason
    ) async -> Bool {

        guard let actor,
              review(withID: reviewID) != nil else {
            return false
        }

        return await store.sendReport(
            target: .review(reviewID),
            actor: actor,
            reason: reason
        )
    }

    @discardableResult
    func cancelReport(
        reviewID: UUID
    ) async -> Bool {

        guard let actor,
              review(withID: reviewID) != nil else {
            return false
        }

        return await store.withdrawReport(
            target: .review(reviewID),
            actor: actor
        )
    }
}
