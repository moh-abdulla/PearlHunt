import Foundation
import Observation
import SwiftUI
import FirebaseFirestore

@MainActor
@Observable
final class F8CommentsViewModel {
    private let session: SessionStore
    private let post: F8Post
    private let commentsBinding: Binding<[F8Comment]>

    init(session: SessionStore, post: F8Post, comments: Binding<[F8Comment]>) {
        self.session = session
        self.post = post
        self.commentsBinding = comments
        self.comments = comments.wrappedValue
    }

    private(set) var comments: [F8Comment] {
        didSet {
            commentsBinding.wrappedValue = comments
        }
    }

    var commentText = ""
    var savingComment = false
    var commentError: String?

    private var isPersistedPost: Bool {
        post.authorID != nil
    }

    var optionsID: UUID?
    var editingID: UUID?
    var replyingTo: F8Comment?
    var notice: String?

    var composerResetID = UUID()

    var userID: String? {
        session.currentUser?.id
    }

    func isMine(
        _ comment: F8Comment
    ) -> Bool {

        guard let userID else {
            return false
        }

        return comment.authorID == userID
    }

    private var cleanText: String {

        commentText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
    }

    var canPost: Bool {

        userID != nil
        && !cleanText.isEmpty
        && commentText.count <= f8CommentLimit
    }

    var visibleComments: [F8Comment] {

        comments.filter { comment in

            comment.reportCount < f8ReportLimit
            || isMine(comment)
            || (
                userID.map {
                    comment.reports[$0] != nil
                } ?? false
            )
        }
    }

    // MARK: - Reset Composer

    func resetComposer() {

        editingID = nil
        replyingTo = nil
        commentText = ""
        composerResetID = UUID()
    }

    // MARK: - Publish Comment

    func publishComment() {

        guard canPost, !savingComment,
              let user = session.currentUser,
              let uid = user.id else { return }

        let comment: F8Comment

        if let id = editingID {
            guard var current = comments.first(
                where: { $0.id == id }
            ), isMine(current) else { return }

            if current.text == cleanText {
                resetComposer()
                return
            }

            current.text = cleanText
            current.edited = true
            comment = current
        } else {
            comment = F8Comment(
                authorName: user.fullName,
                text: cleanText,
                authorID: uid,
                replyToName: replyingTo?.authorName
            )
        }

        if !isPersistedPost {
            applyComment(comment)
            resetComposer()
            return
        }

        savingComment = true

        Task { @MainActor in
            defer { savingComment = false }

            do {
                var stored = comment
                stored.reports = [:]
                stored.remoteReportCount = nil

                try await F8CommunityService.saveComment(stored, postID: post.id)

                guard userID == uid else { return }

                applyComment(comment)
                resetComposer()

            } catch {
                commentError = error.localizedDescription
            }
        }
    }

    private func applyComment(_ comment: F8Comment) {
        if let index = comments.firstIndex(
            where: { $0.id == comment.id }
        ) {
            comments[index] = comment
        } else {
            comments.append(comment)
        }
    }

    // MARK: - Delete Comment

    func deleteComment(_ id: UUID) {

        guard !savingComment,
              let comment = comments.first(
                  where: { $0.id == id }
              ),
              isMine(comment) else { return }

        if !isPersistedPost {
            finishDeleteComment(id)
            return
        }

        savingComment = true

        Task { @MainActor in
            defer { savingComment = false }

            do {
                try await F8CommunityService.deleteComment(id, postID: post.id)

                finishDeleteComment(id)

            } catch {
                commentError = error.localizedDescription
            }
        }
    }

    private func finishDeleteComment(_ id: UUID) {
        comments.removeAll { $0.id == id }
        optionsID = nil

        if editingID == id || replyingTo?.id == id {
            resetComposer()
        }

        notice = "Comment deleted."
    }

    // MARK: - Report Comment

    func reportComment(
        _ id: UUID,
        reason: F8ReportReason?
    ) {

        guard let uid = userID,
              let index = comments.firstIndex(
                  where: { $0.id == id }
              ),
              !isMine(comments[index]) else {
            return
        }

        if isPersistedPost {

            guard !savingComment else { return }

            savingComment = true
            optionsID = nil

            Task { @MainActor in
                defer { savingComment = false }

                do {
                    let collection = F8CommunityService.commentReports(id, postID: post.id)

                    try await f8WriteReport(
                        collection, uid: uid, reason: reason
                    )

                    let status = try await f8ReadReports(
                        collection, uid: uid
                    )

                    guard userID == uid,
                          let currentIndex = comments.firstIndex(
                            where: { $0.id == id }
                          ) else { return }

                    comments[currentIndex].remoteReportCount = status.0
                    comments[currentIndex].reports = status.1

                    notice = reason == nil
                        ? "Report cancelled."
                        : "Report submitted."

                } catch {
                    commentError = error.localizedDescription
                }
            }

            return
        }

        if let reason {

            guard comments[index].reports[uid] == nil else {
                return
            }

            comments[index].reports[uid] = reason

            notice = "Report submitted."

        } else {

            comments[index].reports.removeValue(
                forKey: uid
            )

            notice = "Report cancelled."
        }

        optionsID = nil
    }
}
