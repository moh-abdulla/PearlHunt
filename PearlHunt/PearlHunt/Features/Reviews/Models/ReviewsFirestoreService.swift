import Foundation
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class ReviewsFirestoreService {

    private var db: Firestore {
        Firestore.firestore()
    }

    enum ServiceError: LocalizedError {

        case unauthorized
        case invalidData

        var errorDescription: String? {

            switch self {

            case .unauthorized:
                return "Unauthorized operation."

            case .invalidData:
                return "Invalid review data."
            }
        }
    }

    // MARK: - Authentication

    private func verifyUser(
        _ userID: String
    ) throws {

        guard !userID.isEmpty,
              Auth.auth().currentUser?.uid == userID
        else {
            throw ServiceError.unauthorized
        }
    }

    // MARK: - Review Reference

    private func reviewDocument(
        _ review: ActivityReview
    ) -> DocumentReference {

        db.collection(FirestoreCollections.reviews)
            .document(review.listingID)
            .collection("entries")
            .document(review.authorID)
    }

    // Check the current document before modifying it. This prevents a stale
    // screen from editing a different review or an already hidden review.
    private func updateReview(
        _ review: ActivityReview,
        changes: [String: Any],
        expectedReplyID: UUID? = nil,
        requiresEmptyReply: Bool = false
    ) async throws {
        let reference = reviewDocument(review)
        let reviewID = review.id.uuidString.lowercased()
        let replyID = expectedReplyID?.uuidString.lowercased()
        _ = try await db.runTransaction { transaction, errorPointer in
            do {
                let snapshot = try transaction.getDocument(reference)
                let invalid = NSError(domain: "Reviews", code: 3,
                    userInfo: [NSLocalizedDescriptionKey: "The review has changed. Reload and try again."])
                guard let fields = snapshot.data(),
                      (fields["id"] as? String)?.lowercased() == reviewID,
                      fields["isDeleted"] as? Bool != true,
                      fields["commentRemoved"] as? Bool != true,
                      fields["ratingRemoved"] as? Bool != true,
                      (fields["activeReviewReportCount"] as? Int ?? 0) < 3 else { throw invalid }
                let reply = fields["reply"] as? [String: Any]
                if requiresEmptyReply && reply != nil { throw invalid }
                if let replyID {
                    guard (reply?["id"] as? String)?.lowercased() == replyID,
                          reply?["isRemoved"] as? Bool != true,
                          (fields["activeReplyReportCount"] as? Int ?? 0) < 3 else { throw invalid }
                }
                transaction.updateData(changes, forDocument: reference)
                return true
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }

    // MARK: - Upload Photo

    private func uploadPhoto(
        _ data: Data
    ) async throws -> String {

        guard !data.isEmpty,
              data.count <= ActivityReview.maxPhotoBytes
        else {
            throw ServiceError.invalidData
        }

        let url = try await CloudinaryService.shared
            .uploadImage(
                data,
                folder: "reviews"
            )

        return url.absoluteString
    }

    // MARK: - Create Review

    func createReview(
        _ review: ActivityReview
    ) async throws {

        try verifyUser(review.authorID)

        var data = try Firestore.Encoder()
            .encode(review)

        data.removeValue(forKey: "photoData")

        data["activeReviewReportCount"] = 0
        data["activeReplyReportCount"] = 0

        if let photo = review.photoData {

            data["photoURL"] =
                try await uploadPhoto(photo)
        }

        let reference = reviewDocument(review)
        let fields = data
        _ = try await db.runTransaction { transaction, errorPointer in
            do {
                let existing = try transaction.getDocument(reference)
                if existing.exists && existing.data()?["isDeleted"] as? Bool != true {
                    throw NSError(domain: "Reviews", code: 1,
                                  userInfo: [NSLocalizedDescriptionKey: "You have already reviewed this activity."])
                }
                transaction.setData(fields, forDocument: reference)
                return true
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }

    // MARK: - Edit Review

    func editReview(
        _ review: ActivityReview,
        photoChanged: Bool
    ) async throws {

        try verifyUser(review.authorID)

        var changes: [String: Any] = [

            "comment": review.comment,
            "editedAt": FieldValue.serverTimestamp()
        ]

        if photoChanged {

            if let photo = review.photoData {

                changes["photoURL"] =
                    try await uploadPhoto(photo)

            } else {

                changes["photoURL"] =
                    FieldValue.delete()
            }
        }

        try await updateReview(review, changes: changes)
    }

    // MARK: - Delete Review

    func deleteReview(
        _ review: ActivityReview
    ) async throws {

        try verifyUser(review.authorID)

        try await updateReview(review, changes: ["isDeleted": true])
    }

    // MARK: - Post or Edit Reply

    func saveReply(
        review: ActivityReview,
        listing: ReviewListing,
        actor: ReviewActor,
        isNew: Bool
    ) async throws {

        try verifyUser(actor.id)

        guard actor.role == .provider,
              listing.id == review.listingID,
              listing.providerID == actor.id,
              let reply = review.reply,
              reply.authorID == actor.id
        else {
            throw ServiceError.unauthorized
        }

        let data = try Firestore.Encoder()
            .encode(reply)

        var changes: [String: Any] = ["reply": data]
        if isNew { changes["activeReplyReportCount"] = 0 }
        try await updateReview(review, changes: changes,
                               expectedReplyID: isNew ? nil : reply.id,
                               requiresEmptyReply: isNew)
    }

    // MARK: - Delete Reply

    func deleteReply(
        review: ActivityReview,
        listing: ReviewListing,
        actor: ReviewActor
    ) async throws {

        try verifyUser(actor.id)

        guard actor.role == .provider,
              listing.id == review.listingID,
              listing.providerID == actor.id,
              let reply = review.reply,
              reply.authorID == actor.id
        else {
            throw ServiceError.unauthorized
        }

        try await updateReview(review, changes: [
            "reply": FieldValue.delete(),
            "activeReplyReportCount": 0
        ], expectedReplyID: reply.id)
    }

    // MARK: - Report Reference

    private func reportDocument(
        listingID: String,
        target: ReviewContentTarget,
        reporterID: String
    ) -> DocumentReference {

        let targetKey: String

        switch target {

        case .review(let id):
            targetKey = "review-\(id.uuidString)"

        case .reply(let id):
            targetKey = "reply-\(id.uuidString)"
        }

        return db
            .collection(FirestoreCollections.reviewReports)
            .document(listingID)
            .collection("entries")
            .document("\(targetKey)-\(reporterID)")
    }

    // MARK: - Report / Cancel (atomic report and counter update)

    func updateReport(
        _ report: ReviewReport,
        review: ActivityReview,
        actor: ReviewActor,
        cancelling: Bool
    ) async throws -> Int {
        try verifyUser(actor.id)
        guard actor.id == report.reporterID,
              actor.role == .explorer || actor.role == .provider else {
            throw ServiceError.unauthorized
        }
        let reviewRef = reviewDocument(review)
        let reportRef = reportDocument(listingID: review.listingID,
                                       target: report.target, reporterID: actor.id)
        let countField: String
        let targetID: String
        let isReply: Bool
        switch report.target {
        case .review(let id):
            countField = "activeReviewReportCount"
            targetID = id.uuidString
            isReply = false
        case .reply(let id):
            countField = "activeReplyReportCount"
            targetID = id.uuidString
            isReply = true
        }
        let actorID = actor.id
        let fields = try Firestore.Encoder().encode(report)
        // My earlier report on this, if any. Read before the transaction: the rules only let me read
        // a report that exists and is mine, so a first report is refused there (treated as "none yet").
        let oldState = (try? await reportRef.getDocument())?.data()?["state"] as? String
        let result = try await db.runTransaction { transaction, errorPointer in
            do {
                let reviewSnapshot = try transaction.getDocument(reviewRef)
                let invalid = NSError(domain: "Reviews", code: 2,
                    userInfo: [NSLocalizedDescriptionKey: "This report can no longer be changed."])
                guard let reviewFields = reviewSnapshot.data(),
                      reviewFields["isDeleted"] as? Bool != true else { throw invalid }
                let targetFields: [String: Any]
                if isReply {
                    guard let reply = reviewFields["reply"] as? [String: Any] else { throw invalid }
                    targetFields = reply
                } else {
                    targetFields = reviewFields
                }
                guard let storedID = targetFields["id"] as? String,
                      storedID.lowercased() == targetID.lowercased(),
                      let owner = targetFields["authorID"] as? String,
                      owner != actorID else { throw invalid }
                let count = reviewFields[countField] as? Int ?? 0
                guard count >= 0 else { throw invalid }
                let next: Int
                if cancelling {
                    guard oldState == "active", count > 0 else { throw invalid }
                    next = count - 1
                    transaction.updateData(["state": "cancelled"], forDocument: reportRef)
                } else {
                    guard oldState == nil || oldState == "cancelled",
                          count < 3,
                          reviewFields["commentRemoved"] as? Bool != true,
                          reviewFields["ratingRemoved"] as? Bool != true,
                          (reviewFields["activeReviewReportCount"] as? Int ?? 0) < 3,
                          targetFields["isRemoved"] as? Bool != true else { throw invalid }
                    next = count + 1
                    transaction.setData(fields, forDocument: reportRef)
                }
                transaction.updateData([countField: next], forDocument: reviewRef)
                return NSNumber(value: next)
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        guard let count = result as? NSNumber else { throw ServiceError.invalidData }
        return count.intValue
    }

    // MARK: - Read reviews, including hidden ratings

    func fetchReviews(listingID: String) async throws
        -> (reviews: [ActivityReview], counts: [ReviewContentTarget: Int]) {
        guard Auth.auth().currentUser != nil else { throw ServiceError.unauthorized }
        let snapshot = try await db.collection(FirestoreCollections.reviews)
            .document(listingID).collection("entries")
            .whereField("isDeleted", isEqualTo: false)
            .getDocuments(source: .server)
        var results: [ActivityReview] = []
        var counts: [ReviewContentTarget: Int] = [:]
        for document in snapshot.documents {
            var review = try document.data(as: ActivityReview.self)
            let fields = document.data()
            let count = fields["activeReviewReportCount"] as? Int ?? 0
            counts[.review(review.id)] = count
            if let reply = review.reply {
                counts[.reply(reply.id)] = fields["activeReplyReportCount"] as? Int ?? 0
            }
            if !review.commentRemoved, !review.ratingRemoved, count < 3,
               let photoURL = fields["photoURL"] as? String,
               let url = URL(string: photoURL), url.scheme == "https" {
                if let (data, response) = try? await URLSession.shared.data(from: url),
                   let http = response as? HTTPURLResponse,
                   (200...299).contains(http.statusCode),
                   data.count <= ActivityReview.maxPhotoBytes {
                    review.photoData = data
                }
            }
            results.append(review)
        }
        return (results, counts)
    }

    // MARK: - Fetch My Reports

    func fetchMyReports(
        listingID: String,
        actorID: String
    ) async throws -> [ReviewReport] {

        try verifyUser(actorID)

        let snapshot = try await db
            .collection(FirestoreCollections.reviewReports)
            .document(listingID)
            .collection("entries")
            .whereField("reporterID", isEqualTo: actorID)
            .getDocuments(source: .server)

        return try snapshot.documents.map {
            try $0.data(as: ReviewReport.self)
        }
    }

    // MARK: - Admin: Reported Content

    private func verifyAdmin(_ actor: ReviewActor) throws {
        try verifyUser(actor.id)
        guard actor.role == .admin else { throw ServiceError.unauthorized }
    }

    private func activeReports(listingID: String) async throws -> [(DocumentReference, ReviewReport)] {
        let snapshot = try await db.collection(FirestoreCollections.reviewReports)
            .document(listingID).collection("entries")
            .whereField("state", isEqualTo: ReviewReportState.active.rawValue)
            .getDocuments(source: .server)
        return snapshot.documents.compactMap { document in
            (try? document.data(as: ReviewReport.self)).map { (document.reference, $0) }
        }
    }

    /// Every review or reply that still has active reports, across all listings.
    /// Goes listing by listing so only the automatic single-field indexes are needed.
    func fetchReportedReviews(actor: ReviewActor) async throws -> [ReportedReview] {
        try verifyAdmin(actor)
        let listings = try await db.collection(FirestoreCollections.listings).getDocuments(source: .server)
        var results: [ReportedReview] = []
        for listing in listings.documents {
            let entries = try await db.collection(FirestoreCollections.reviews)
                .document(listing.documentID).collection("entries")
                .whereField("isDeleted", isEqualTo: false)
                .getDocuments(source: .server)
            let reported = entries.documents.filter {
                ($0.data()["activeReviewReportCount"] as? Int ?? 0) > 0
                || ($0.data()["activeReplyReportCount"] as? Int ?? 0) > 0
            }
            guard !reported.isEmpty else { continue }
            let reports = try await activeReports(listingID: listing.documentID).map(\.1)
            let title = listing.data()["title"] as? String ?? "Activity"
            for document in reported {
                guard let review = try? document.data(as: ActivityReview.self) else { continue }
                let fields = document.data()
                var reasons: [ReviewContentTarget: [ReviewReportReason]] = [:]
                for report in reports { reasons[report.target, default: []].append(report.reason) }
                results.append(ReportedReview(
                    review: review,
                    listingTitle: title,
                    reviewReportCount: fields["activeReviewReportCount"] as? Int ?? 0,
                    replyReportCount: review.reply == nil ? 0 : fields["activeReplyReportCount"] as? Int ?? 0,
                    reasons: reasons
                ))
            }
        }
        return results
    }

    // MARK: - Admin: Save Decision

    /// Closes the active reports on one review or reply and applies the admin's decision
    /// in a single transaction, so the counter, the report states and the content always agree.
    func moderate(
        review: ActivityReview,
        target: ReviewContentTarget,
        decision: ReviewModerationDecision,
        actor: ReviewActor
    ) async throws {
        try verifyAdmin(actor)
        let reviewRef = reviewDocument(review)
        let reportRefs = try await activeReports(listingID: review.listingID)
            .filter { $0.1.target == target }
            .map(\.0)
        let countField: String
        let targetID: String
        var changes: [String: Any] = [
            "moderatedBy": actor.id,
            "moderatedAt": FieldValue.serverTimestamp()
        ]
        switch (target, decision) {
        case (.review(let id), _):
            countField = "activeReviewReportCount"
            targetID = id.uuidString
            if decision != .restore { changes["commentRemoved"] = true }
            if decision == .removeReviewAndRating { changes["ratingRemoved"] = true }
        case (.reply, .removeReviewAndRating):
            throw ServiceError.invalidData
        case (.reply(let id), _):
            countField = "activeReplyReportCount"
            targetID = id.uuidString
            if decision == .removeContent { changes["reply.isRemoved"] = true }
        }
        let reportState: ReviewReportState = decision == .restore ? .dismissed : .upheld
        let adminID = actor.id
        let baseChanges = changes
        let isReply = if case .reply = target { true } else { false }

        _ = try await db.runTransaction { transaction, errorPointer in
            do {
                let snapshot = try transaction.getDocument(reviewRef)
                let invalid = NSError(domain: "Reviews", code: 4,
                    userInfo: [NSLocalizedDescriptionKey: "This content has changed. Reload and try again."])
                guard let fields = snapshot.data(), fields["isDeleted"] as? Bool != true else { throw invalid }
                let targetFields = isReply ? fields["reply"] as? [String: Any] : fields
                guard (targetFields?["id"] as? String)?.lowercased() == targetID.lowercased() else { throw invalid }
                // Reports that arrived after the query above stay active and keep counting.
                let count = fields[countField] as? Int ?? 0
                var update = baseChanges
                update[countField] = max(0, count - reportRefs.count)
                transaction.updateData(update, forDocument: reviewRef)
                for reportRef in reportRefs {
                    transaction.updateData([
                        "state": reportState.rawValue,
                        "decidedBy": adminID,
                        "decidedAt": FieldValue.serverTimestamp()
                    ], forDocument: reportRef)
                }
                return true
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }
}
