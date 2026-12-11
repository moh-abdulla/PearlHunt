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

            "rating": review.rating,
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
        let result = try await db.runTransaction { transaction, errorPointer in
            do {
                let reviewSnapshot = try transaction.getDocument(reviewRef)
                let reportSnapshot = try transaction.getDocument(reportRef)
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
                let oldState = reportSnapshot.data()?["state"] as? String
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
}
