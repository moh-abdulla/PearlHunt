import Foundation
import Observation

@MainActor
@Observable
final class ReviewsStore {

    // MARK: - Stored Data

    private(set) var listings: [ReviewListing] = []
    private(set) var reviews: [ActivityReview] = []
    private(set) var reports: [ReviewReport] = []

    let reportThreshold = 3
    let textLimit = 500
    let reviewTextLimit = 500
    @ObservationIgnored private let firestoreService = ReviewsFirestoreService()
    let usesFirebase: Bool
    private(set) var isSaving = false
    private(set) var isLoading = false
    private(set) var storageError: String?
    private var cloudCounts: [ReviewContentTarget: Int] = [:]
    private var loadedListings: Set<String> = []
    private var currentActorID: String?
    private var loadToken = UUID()

    init(usesFirebase: Bool = false) {
        self.usesFirebase = usesFirebase
    }

    // MARK: - Firebase reading

    func refresh(listing: ReviewListing, actor: ReviewActor) async {
        if let index = listings.firstIndex(where: { $0.id == listing.id }) {
            listings[index] = listing
        } else {
            listings.append(listing)
        }
        guard usesFirebase, !isSaving else { return }
        if currentActorID != actor.id {
            reviews = []
            reports = []
            cloudCounts = [:]
            loadedListings = []
            currentActorID = actor.id
        }
        let token = UUID()
        loadToken = token
        loadedListings.remove(listing.id)
        isLoading = true
        storageError = nil
        defer { if loadToken == token { isLoading = false } }
        do {
            let remote = try await firestoreService.fetchReviews(listingID: listing.id)
            let myReports = try await firestoreService.fetchMyReports(listingID: listing.id, actorID: actor.id)
            guard !Task.isCancelled, loadToken == token else { return }
            let old = reviews.filter { $0.listingID == listing.id }
            var oldTargets = Set(old.map { ReviewContentTarget.review($0.id) })
            for record in old {
                if let reply = record.reply { oldTargets.insert(.reply(reply.id)) }
            }
            reviews.removeAll { $0.listingID == listing.id }
            reports.removeAll { oldTargets.contains($0.target) }
            for target in oldTargets { cloudCounts.removeValue(forKey: target) }
            reviews.append(contentsOf: remote.reviews)
            reports.append(contentsOf: myReports)
            cloudCounts.merge(remote.counts) { _, latest in latest }
            loadedListings.insert(listing.id)
        } catch {
            guard !Task.isCancelled, loadToken == token else { return }
            storageError = error.localizedDescription
        }
    }

    /// True once this listing's reviews have been read from Firestore for the current user.
    func hasLoaded(listingID: String) -> Bool {
        loadedListings.contains(listingID)
    }

    // MARK: - Firebase writing (local mode is for tests only)

    private func ready(listingID: String, actor: ReviewActor) -> Bool {
        guard !isSaving, !isLoading else { return false }
        guard usesFirebase else { return true }
        guard currentActorID == actor.id, loadedListings.contains(listingID) else {
            storageError = "Unable to save. Reload the reviews first."
            return false
        }
        return true
    }

    private func persist(_ operation: () async throws -> Void) async -> Bool {
        isSaving = true
        storageError = nil
        defer { isSaving = false }
        do {
            try await operation()
            return true
        } catch {
            storageError = error.localizedDescription
            return false
        }
    }

    func saveNewReview(listingID: String, actor: ReviewActor, rating: Double,
                       comment: String, hasAttended: Bool, photoData: Data?) async -> Bool {
        guard ready(listingID: listingID, actor: actor) else { return false }
        let previous = reviews
        guard let id = createReview(listingID: listingID, actor: actor, rating: rating,
            comment: comment, hasAttended: hasAttended, photoData: photoData),
              let record = reviews.first(where: { $0.id == id }) else { return false }
        guard usesFirebase else { return true }
        reviews = previous
        guard await persist({ try await firestoreService.createReview(record) }) else { return false }
        reviews.append(record)
        cloudCounts[.review(record.id)] = 0
        return true
    }

    func saveEditedReview(id: UUID, actor: ReviewActor, rating: Double,
                          comment: String, photoData: Data?) async -> Bool {
        guard let i = index(for: .review(id)), ready(listingID: reviews[i].listingID, actor: actor) else { return false }
        let previous = reviews[i]
        guard editReview(id: id, actor: actor, rating: rating, comment: comment, photoData: photoData) else { return false }
        let record = reviews[i]
        guard usesFirebase else { return true }
        reviews[i] = previous
        guard await persist({ try await firestoreService.editReview(record, photoChanged: previous.photoData != record.photoData) }) else { return false }
        reviews[i] = record
        return true
    }

    func removeReview(id: UUID, actor: ReviewActor) async -> Bool {
        guard let i = index(for: .review(id)), ready(listingID: reviews[i].listingID, actor: actor) else { return false }
        let previous = reviews[i]
        guard deleteReview(id: id, actor: actor) else { return false }
        let record = reviews[i]
        guard usesFirebase else { return true }
        reviews[i] = previous
        guard await persist({ try await firestoreService.deleteReview(record) }) else { return false }
        reviews[i] = record
        return true
    }

    func saveProviderReply(reviewID: UUID, actor: ReviewActor, text: String) async -> Bool {
        guard let i = index(for: .review(reviewID)), ready(listingID: reviews[i].listingID, actor: actor),
              let listing = listings.first(where: { $0.id == reviews[i].listingID }) else { return false }
        let previous = reviews[i]
        guard postReply(reviewID: reviewID, actor: actor, text: text) else { return false }
        let record = reviews[i]
        guard usesFirebase else { return true }
        reviews[i] = previous
        guard await persist({ try await firestoreService.saveReply(review: record, listing: listing, actor: actor, isNew: previous.reply == nil) }) else { return false }
        reviews[i] = record
        if previous.reply == nil, let reply = record.reply { cloudCounts[.reply(reply.id)] = 0 }
        return true
    }

    func removeProviderReply(reviewID: UUID, actor: ReviewActor) async -> Bool {
        guard let i = index(for: .review(reviewID)), ready(listingID: reviews[i].listingID, actor: actor),
              let listing = listings.first(where: { $0.id == reviews[i].listingID }) else { return false }
        let previous = reviews[i]
        guard deleteReply(reviewID: reviewID, actor: actor) else { return false }
        let record = reviews[i]
        guard usesFirebase else { return true }
        reviews[i] = previous
        guard await persist({ try await firestoreService.deleteReply(review: previous, listing: listing, actor: actor) }) else { return false }
        reviews[i] = record
        if let reply = previous.reply { cloudCounts.removeValue(forKey: .reply(reply.id)) }
        return true
    }

    func sendReport(target: ReviewContentTarget, actor: ReviewActor, reason: ReviewReportReason) async -> Bool {
        guard let i = index(for: target), ready(listingID: reviews[i].listingID, actor: actor) else { return false }
        let previous = reports
        guard submitReport(target: target, actor: actor, reason: reason), let report = reports.last else { return false }
        guard usesFirebase else { return true }
        reports = previous
        let review = reviews[i]
        var count = 0
        guard await persist({ count = try await firestoreService.updateReport(report, review: review, actor: actor, cancelling: false) }) else { return false }
        reports.removeAll { $0.target == target && $0.reporterID == actor.id }
        reports.append(report)
        cloudCounts[target] = count
        return true
    }

    func withdrawReport(target: ReviewContentTarget, actor: ReviewActor) async -> Bool {
        guard let i = index(for: target), ready(listingID: reviews[i].listingID, actor: actor),
              let report = reports.first(where: { $0.target == target && $0.reporterID == actor.id && $0.state == .active }) else { return false }
        let previous = reports
        guard cancelReport(target: target, actor: actor) else { return false }
        let updated = reports
        guard usesFirebase else { return true }
        reports = previous
        let review = reviews[i]
        var count = 0
        guard await persist({ count = try await firestoreService.updateReport(report, review: review, actor: actor, cancelling: true) }) else { return false }
        reports = updated
        cloudCounts[target] = count
        return true
    }

    // MARK: - Admin moderation (Reports tab)

    private(set) var reportedReviews: [ReportedReview] = []

    /// Loads every review or reply with active reports, hidden ones (3+ reports) first.
    func loadReportedReviews(actor: ReviewActor) async {
        guard actor.role == .admin, !isSaving else { return }
        isLoading = true
        storageError = nil
        defer { isLoading = false }
        do {
            let items = usesFirebase
                ? try await firestoreService.fetchReportedReviews(actor: actor)
                : localReportedReviews()
            reportedReviews = items.sorted {
                (max($0.reviewReportCount, $0.replyReportCount), $0.review.createdAt)
                    > (max($1.reviewReportCount, $1.replyReportCount), $1.review.createdAt)
            }
        } catch {
            storageError = error.localizedDescription
        }
    }

    private func localReportedReviews() -> [ReportedReview] {
        reviews.filter { !$0.isDeleted }.compactMap { review in
            let replyCount = review.reply.map { reportCount(for: .reply($0.id)) } ?? 0
            let item = ReportedReview(
                review: review,
                listingTitle: listings.first { $0.id == review.listingID }?.title ?? "Activity",
                reviewReportCount: reportCount(for: .review(review.id)),
                replyReportCount: replyCount,
                reasons: Dictionary(grouping: reports.filter { $0.state == .active }, by: \.target)
                    .mapValues { $0.map(\.reason) }
            )
            return item.isEmpty ? nil : item
        }
    }

    /// Saves the admin's decision and updates the queue: restore dismisses the reports,
    /// a removal upholds them. Ratings stay in the average unless the rating is removed too.
    func applyModeration(item: ReportedReview, target: ReviewContentTarget,
                         decision: ReviewModerationDecision, actor: ReviewActor) async -> Bool {
        guard !isSaving, !isLoading, actor.role == .admin,
              let q = reportedReviews.firstIndex(where: { $0.id == item.id }) else { return false }
        if usesFirebase {
            guard await persist({
                try await firestoreService.moderate(review: item.review, target: target,
                                                    decision: decision, actor: actor)
            }) else { return false }
        } else {
            guard moderate(target: target, actor: actor, decision: decision) else { return false }
        }

        var updated = reportedReviews[q]
        switch target {
        case .review:
            updated.reviewReportCount = 0
            if decision != .restore { updated.review.commentRemoved = true }
            if decision == .removeReviewAndRating { updated.review.ratingRemoved = true }
        case .reply:
            updated.replyReportCount = 0
            if decision == .removeContent { updated.review.reply?.isRemoved = true }
        }
        updated.reasons[target] = nil
        cloudCounts[target] = 0
        if let i = index(for: .review(item.id)) { reviews[i] = updated.review }

        if updated.isEmpty {
            reportedReviews.remove(at: q)
        } else {
            reportedReviews[q] = updated
        }
        return true
    }

    // MARK: - Listings

    func replaceListings(_ items: [ReviewListing]) {

        listings = items
    }

    func listings(
        for providerID: String
    ) -> [ReviewListing] {

        listings.filter {
            $0.providerID == providerID
        }
    }

    // MARK: - Reviews

    func reviews(
        for listingID: String
    ) -> [ActivityReview] {

        reviews.filter {
            $0.listingID == listingID
            && !$0.isDeleted
        }
    }

    // MARK: - Average Rating

    func ratingSummary(
        for listingID: String
    ) -> (average: Double?, count: Int) {

        let ratings = reviews(for: listingID)
            .filter { !$0.ratingRemoved }
            .map(\.rating)

        guard !ratings.isEmpty else {
            return (nil, 0)
        }

        let average = ratings.reduce(0.0, +)
            / Double(ratings.count)

        return (average, ratings.count)
    }

    // MARK: - Text Validation

    private func clean(
        _ text: String,
        limit: Int = 500
    ) -> String? {

        let value = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return !value.isEmpty
            && text.count <= limit
            ? value
            : nil
    }
    // MARK: - Create Review

    @discardableResult
    func createReview(
        listingID: String,
        actor: ReviewActor,
        rating: Double,
        comment: String,
        hasAttended: Bool,
        photoData: Data? = nil
    ) -> UUID? {

        guard !actor.id.isEmpty,

              actor.role == .explorer
                || actor.role == .provider,

              hasAttended,

              (0.5...5.0).contains(rating),

              (rating * 2).rounded() == rating * 2,

              let text = clean(
                  comment,
                  limit: reviewTextLimit
              ),

              photoData.map({
                  !$0.isEmpty &&
                  $0.count <= ActivityReview.maxPhotoBytes
              }) ?? true,

              let listing = listings.first(
                  where: { $0.id == listingID }
              ),

              listing.providerID != actor.id,

              !reviews.contains(where: {
                  $0.listingID == listingID
                  && $0.authorID == actor.id
                  && !$0.isDeleted
              })

        else {
            return nil
        }

        let review = ActivityReview(
            id: UUID(),
            listingID: listingID,
            authorID: actor.id,
            authorName: actor.name,
            rating: rating,
            comment: text,
            photoData: photoData,
            createdAt: .now
        )

        reviews.append(review)

        return review.id
    }

    // MARK: - Edit Review

    @discardableResult
    func editReview(
        id: UUID,
        actor: ReviewActor,
        rating: Double,
        comment: String,
        photoData: Data?
    ) -> Bool {

        guard let i = index(for: .review(id)),

              reviews[i].authorID == actor.id,

              status(of: .review(id)) == .visible,

              (0.5...5.0).contains(rating),

              (rating * 2).rounded() == rating * 2,

              let text = clean(
                  comment,
                  limit: reviewTextLimit
              ),

              photoData.map({
                  !$0.isEmpty &&
                  $0.count <= ActivityReview.maxPhotoBytes
              }) ?? true

        else {
            return false
        }

        if reviews[i].rating != rating
            || reviews[i].comment != text
            || reviews[i].photoData != photoData {

            reviews[i].rating = rating
            reviews[i].comment = text
            reviews[i].photoData = photoData
            reviews[i].editedAt = .now
        }

        return true
    }

    // MARK: - Delete Review

    @discardableResult
    func deleteReview(
        id: UUID,
        actor: ReviewActor
    ) -> Bool {

        guard let i = index(for: .review(id)),

              reviews[i].authorID == actor.id,

              !reviews[i].isDeleted

        else {
            return false
        }

        reviews[i].isDeleted = true

        return true
    }

    // MARK: - Check Listing Ownership

    private func ownsListing(
        _ review: ActivityReview,
        actor: ReviewActor
    ) -> Bool {

        actor.role == .provider
        && listings.contains {
            $0.id == review.listingID
            && $0.providerID == actor.id
        }
    }

    // MARK: - Post or Edit Provider Reply

    @discardableResult
    func postReply(
        reviewID: UUID,
        actor: ReviewActor,
        text: String
    ) -> Bool {

        guard let i = index(for: .review(reviewID)),

              ownsListing(reviews[i], actor: actor),

              status(of: .review(reviewID)) == .visible,

              let value = clean(text)

        else {
            return false
        }

        if var reply = reviews[i].reply {

            guard reply.authorID == actor.id,

                  status(of: .reply(reply.id)) == .visible

            else {
                return false
            }

            if reply.text != value {

                reply.text = value
                reply.editedAt = .now

                reviews[i].reply = reply
            }

        } else {

            reviews[i].reply = ProviderReviewReply(
                id: UUID(),
                authorID: actor.id,
                text: value,
                createdAt: .now
            )
        }

        return true
    }

    // MARK: - Delete Provider Reply

    @discardableResult
    func deleteReply(
        reviewID: UUID,
        actor: ReviewActor
    ) -> Bool {

        guard let i = index(for: .review(reviewID)),

              ownsListing(reviews[i], actor: actor),

              let reply = reviews[i].reply,

              reply.authorID == actor.id,

              status(of: .review(reviewID)) == .visible,

              status(of: .reply(reply.id)) == .visible

        else {
            return false
        }

        reviews[i].reply = nil

        return true
    }

    // MARK: - Find Content

    private func index(
        for target: ReviewContentTarget
    ) -> Int? {

        switch target {

        case .review(let id):

            return reviews.firstIndex {
                $0.id == id
            }

        case .reply(let id):

            return reviews.firstIndex {
                $0.reply?.id == id
            }
        }
    }

    // MARK: - Count Unique Reports

    func reportCount(
        for target: ReviewContentTarget
    ) -> Int {

        if usesFirebase { return cloudCounts[target] ?? 0 }
        return Set(
            reports.filter {
                $0.target == target
                && $0.state == .active
            }
            .map(\.reporterID)
        ).count
    }

    // MARK: - Content Visibility

    func status(
        of target: ReviewContentTarget
    ) -> ReviewContentStatus {

        guard let i = index(for: target),

              !reviews[i].isDeleted

        else {
            return .removed
        }

        switch target {

        case .review:

            if reviews[i].commentRemoved
                || reviews[i].ratingRemoved {

                return .removed
            }

        case .reply:

            if reviews[i].reply?.isRemoved == true {

                return .removed
            }
        }

        return reportCount(for: target) >= reportThreshold
            ? .underReview
            : .visible
    }

    // MARK: - Check Existing Report

    func hasReported(
        _ target: ReviewContentTarget,
        actorID: String
    ) -> Bool {

        reports.contains {
            $0.target == target
            && $0.reporterID == actorID
            && $0.state == .active
        }
    }

    /// True when an admin already decided on this user's report (dismissed or upheld).
    /// Each account reports a piece of content once, so the report option stays hidden.
    func wasReportDecided(
        _ target: ReviewContentTarget,
        actorID: String
    ) -> Bool {

        reports.contains {
            $0.target == target
            && $0.reporterID == actorID
            && ($0.state == .dismissed || $0.state == .upheld)
        }
    }

    // MARK: - Submit Report

    @discardableResult
    func submitReport(
        target: ReviewContentTarget,
        actor: ReviewActor,
        reason: ReviewReportReason
    ) -> Bool {

        guard !actor.id.isEmpty,

              actor.role == .explorer
                || actor.role == .provider,

              let i = index(for: target),

              status(of: target) == .visible

        else {
            return false
        }

        let owner: String?

        switch target {

        case .review:

            owner = reviews[i].authorID

        case .reply:

            guard status(
                of: .review(reviews[i].id)
            ) == .visible else {
                return false
            }

            owner = reviews[i].reply?.authorID
        }

        guard owner != actor.id,

              !reports.contains(where: {
                  $0.target == target
                  && $0.reporterID == actor.id
                  && $0.state != .cancelled
              })

        else {
            return false
        }

        let report = ReviewReport(
            id: UUID(),
            target: target,
            reporterID: actor.id,
            reason: reason,
            createdAt: .now
        )

        reports.append(report)

        return true
    }

    // MARK: - Cancel Report

    @discardableResult
    func cancelReport(
        target: ReviewContentTarget,
        actor: ReviewActor
    ) -> Bool {

        guard let i = reports.firstIndex(
            where: {
                $0.target == target
                && $0.reporterID == actor.id
                && $0.state == .active
            }
        ) else {
            return false
        }

        reports[i].state = .cancelled

        return true
    }

    // MARK: - Moderation

    @discardableResult
    func moderate(
        target: ReviewContentTarget,
        actor: ReviewActor,
        decision: ReviewModerationDecision
    ) -> Bool {

        guard !usesFirebase,
              actor.role == .admin,

              !actor.id.isEmpty,

              let i = index(for: target),

              reportCount(for: target) > 0

        else {
            return false
        }

        switch (target, decision) {

        case (_, .restore):

            break

        case (.review, .removeContent):

            reviews[i].commentRemoved = true

        case (.review, .removeReviewAndRating):

            reviews[i].commentRemoved = true
            reviews[i].ratingRemoved = true

        case (.reply, .removeContent):

            reviews[i].reply?.isRemoved = true

        case (.reply, .removeReviewAndRating):

            return false
        }

        for j in reports.indices
        where reports[j].target == target
            && reports[j].state == .active {

            reports[j].state =
                decision == .restore
                ? .dismissed
                : .upheld
        }

        return true
    }
}
