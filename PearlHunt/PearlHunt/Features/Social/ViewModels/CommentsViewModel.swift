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
    private let onBlocked: (String) -> Void

    init(session: SessionStore, post: F8Post, comments: Binding<[F8Comment]>, onBlocked: @escaping (String) -> Void) {
        self.session = session
        self.post = post
        self.commentsBinding = comments
        self.onBlocked = onBlocked
        self.comments = comments.wrappedValue
    }

    private var commentsRevision = UUID()
    var loadingComments = false
    var commentsLoadFailed = false

    private(set) var comments: [F8Comment] {
        didSet {
            commentsRevision = UUID()
            commentsBinding.wrappedValue = comments
        }
    }

    var commentText = ""
    var likeBusy: Set<UUID> = []
    var loadedLikeIDs: Set<UUID> = []
    var blockedIDs: Set<String> = []
    var replyLimits: [UUID: Int] = [:]
    private var candidateParents: [UUID: UUID] {
        F8CommentThreadLogic.parentMap(threadCandidates)
    }

    var parentMap: [UUID: UUID] {
        let ids = Set(visibleComments.map { $0.id })
        return candidateParents.filter {
            ids.contains($0.key) && ids.contains($0.value)
        }
    }

    var commentCount: Int {
        visibleComments.filter { !$0.isDeleted }.count
    }

    func replyTargetName(_ comment: F8Comment) -> String? {
        if let id = comment.replyToID ?? parentMap[comment.id],
           comments.first(where: { $0.id == id })?.isDeleted == true {
            return "Deleted comment"
        }
        return comment.replyToName
    }

    func isDirectReply(_ comment: F8Comment, to root: UUID) -> Bool {
        comment.replyToID == root || (comment.replyToID == nil && parentMap[comment.id] == root)
    }

    var roots: [F8Comment] {
        let parents = parentMap
        return F8CommentThreadLogic.sorted(visibleComments.filter { parents[$0.id] == nil })
    }

    func replies(for root: F8Comment) -> [F8Comment] {
        F8CommentThreadLogic.replies(root: root.id, comments: visibleComments, parents: parentMap, creatorID: post.authorID)
    }

    func previewCount(for root: F8Comment, all: [F8Comment]) -> Int {
        all.first.map {
            isCreator($0) && isDirectReply($0, to: root.id)
        } == true ? 1 : 0
    }

    func shownReplies(for root: F8Comment, all: [F8Comment]) -> [F8Comment] {
        let limit = previewCount(for: root, all: all)
            + (replyLimits[root.id] ?? 0)

        guard limit > 0 else { return [] }

        var live = 0

        for (index, reply) in all.enumerated() where !reply.isDeleted {
            live += 1

            if live == limit {
                return Array(all.prefix(index + 1))
            }
        }

        return all
    }

    func showMore(_ root: UUID) {
        // First tap reveals 3 additional replies; subsequent taps reveal 5.
        let previous = replyLimits[root] ?? 0
        replyLimits[root] = previous + (previous == 0 ? 3 : 5)
    }

    func hideReplies(_ root: UUID) {
        replyLimits[root] = nil
    }

    func isCreator(_ comment: F8Comment) -> Bool {
        guard let owner = post.authorID else { return false }
        return !comment.isDeleted && comment.authorID == owner
    }

    func canEdit(_ comment: F8Comment, now: Date = .now) -> Bool {
        !comment.isDeleted && isMine(comment) && F8CommentThreadLogic.canEdit(comment.createdAt, now: now)
    }

    func canLike(_ comment: F8Comment) -> Bool {
        !comment.isDeleted && userID != nil && !likeBusy.contains(comment.id) && (!isPersistedPost || loadedLikeIDs.contains(comment.id))
    }

    func liked(_ comment: F8Comment) -> Bool {
        userID.map { comment.likedBy?.contains($0) == true } ?? false
    }

    func creatorLiked(_ comment: F8Comment) -> Bool {
        post.authorID.map { comment.likedBy?.contains($0) == true } ?? false
    }

    func refreshComments() async {
        guard isPersistedPost, let uid = userID,
              !loadingComments, !savingComment else { return }
        loadingComments = true
        commentsLoadFailed = false
        defer { loadingComments = false }

        let revision = commentsRevision

        do {
            let documents = try await F8CommunityService.loadCommentsFromServer(post.id)
            var fetched: [F8Comment] = []

            for document in documents {
                guard !Task.isCancelled, userID == uid else { return }
                var item = try document.data(as: F8Comment.self)

                if let author = item.authorID,
                   blockedIDs.contains(author) || BlockList.shared.isBlocked(author) {
                    continue
                }

                let status = try await f8ReadReports(
                    document.reference.collection("reports"), uid: uid
                )

                item.remoteReportCount = status.0
                item.reports = status.1
                fetched.append(item)
            }

            guard !Task.isCancelled, userID == uid,
                  !savingComment, commentsRevision == revision else { return }

            let previous = Dictionary(uniqueKeysWithValues: comments.map { ($0.id, $0) })

            comments = fetched.map { value in
                var item = value
                if !item.isDeleted {
                    item.likedBy = previous[item.id]?.likedBy ?? item.likedBy
                }
                return item
            }.sorted { $0.createdAt < $1.createdAt }

            loadedLikeIDs.formIntersection(Set(comments.map(\.id)))

        } catch {
            if !Task.isCancelled && userID == uid {
                commentsLoadFailed = true
                commentError = error.localizedDescription
            }
            return
        }

        await loadLikes()
    }

    func loadLikes() async {
        guard isPersistedPost, let uid = userID else { return }
        for id in visibleComments.filter({ !$0.isDeleted }).map(\.id) {
            if Task.isCancelled || userID != uid { return }
            do {
                let likes = try await F8CommunityService.loadCommentLikes(id, postID: post.id)
                guard !Task.isCancelled, userID == uid else { return }
                if !likeBusy.contains(id), let index = comments.firstIndex(where: { $0.id == id }) {
                    comments[index].likedBy = likes
                    loadedLikeIDs.insert(id)
                }
            } catch {
                if !Task.isCancelled { commentError = error.localizedDescription }
                return
            }
        }
    }

    func toggleLike(_ comment: F8Comment) {
        guard let uid = userID, canLike(comment),
              let current = comments.first(where: { $0.id == comment.id }) else { return }
        let newValue = !liked(current)
        if !isPersistedPost {
            var likes = current.likedBy ?? []
            if newValue { likes.insert(uid) } else { likes.remove(uid) }
            if let index = comments.firstIndex(where: { $0.id == comment.id }) { comments[index].likedBy = likes }
            return
        }
        likeBusy.insert(comment.id)
        Task { @MainActor in
            defer { likeBusy.remove(comment.id) }
            do {
                let likes = try await F8CommunityService.setCommentLike(comment.id, postID: post.id, uid: uid, liked: newValue)
                guard userID == uid, let index = comments.firstIndex(where: { $0.id == comment.id }) else { return }
                comments[index].likedBy = likes
            } catch { commentError = error.localizedDescription }
        }
    }

    func blockUser(_ comment: F8Comment) {
        guard !savingComment, let user = session.currentUser,
              let uid = user.id, let other = comment.authorID, other != uid else { return }
        savingComment = true
        Task { @MainActor in
            defer { savingComment = false }
            do {
                BlockList.shared.start(uid: uid)
                try await BlockList.shared.block(other)
                guard userID == uid else { return }
                blockedIDs.insert(other)
                onBlocked(other)
                comments.removeAll { $0.authorID == other }
                optionsID = nil
                if replyingTo?.authorID == other { resetComposer() }
                notice = "User blocked."
            } catch { commentError = error.localizedDescription }
        }
    }

    var savingComment = false
    var commentError: String?

    private var isPersistedPost: Bool {
        post.authorID != nil
    }

    var optionsID: UUID?
    var editingID: UUID?
    var replyingTo: F8Comment?
    private var noticeRevision = UUID()

    var notice: String? {
        didSet {
            let token = UUID()
            noticeRevision = token

            guard notice != nil else { return }

            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(3))

                guard let self,
                      self.noticeRevision == token else { return }

                self.notice = nil
            }
        }
    }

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
        let candidates = threadCandidates
        let parents = candidateParents

        var keep = Set(
            candidates.filter { !$0.isDeleted }.map { $0.id }
        )

        for comment in candidates where !comment.isDeleted {
            var current = comment.id
            var seen = Set<UUID>()

            while let parent = parents[current],
                  seen.insert(parent).inserted {
                keep.insert(parent)
                current = parent
            }
        }

        return candidates.filter { keep.contains($0.id) }
    }

    private var threadCandidates: [F8Comment] {

        comments.filter { comment in

            if let author = comment.authorID, blockedIDs.contains(author) || BlockList.shared.isBlocked(author) { return false }
            return comment.isDeleted || comment.reportCount < f8ReportLimit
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

        if let target = replyingTo,
           !comments.contains(where: {
               $0.id == target.id && !$0.isDeleted
           }) {
            resetComposer()
            commentError = "This comment is no longer available."
            return
        }

        let comment: F8Comment

        if let id = editingID {
            guard var current = comments.first(
                where: { $0.id == id }
            ), canEdit(current) else {
                commentError = "The five-minute editing period has ended."
                resetComposer()
                return
            }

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
                replyToName: replyingTo?.authorName,
                replyToID: replyingTo?.id,
                threadRootID: replyingTo.map { F8CommentThreadLogic.rootID(for: $0.id, parents: parentMap) }
            )
        }

        let editing = editingID != nil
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

                stored.likedBy = nil
                if editing {
                    guard canEdit(comment) else {
                        commentError = "The five-minute editing period has ended."
                        resetComposer()
                        return
                    }
                    try await F8CommunityService.editComment(stored, postID: post.id)
                } else {
                    try await F8CommunityService.saveComment(stored, postID: post.id)
                }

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
            var updated = comment
            updated.likedBy = comments[index].likedBy
            comments[index] = updated
        } else {
            comments.append(comment)
            loadedLikeIDs.insert(comment.id)
            if let root = comment.threadRootID, let original = roots.first(where: { $0.id == root }) {
                let all = replies(for: original)
                if let index = all.firstIndex(where: { $0.id == comment.id }) {
                    // Reveal the freshly posted reply without hiding any already visible reply.
                    let preview = previewCount(for: original, all: all)
                    let needed = max(
                        0,
                        all.prefix(index + 1).filter { !$0.isDeleted }.count - preview
                    )
                    if needed > 0 { replyLimits[root] = max(replyLimits[root] ?? 0, needed) }
                }
            }
        }
    }

    // MARK: - Delete Comment

    func deleteComment(_ id: UUID) {

        guard !savingComment,
              let comment = comments.first(
                  where: { $0.id == id }
              ),
              !comment.isDeleted, isMine(comment) else { return }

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
        guard let index = comments.firstIndex(
            where: { $0.id == id }
        ) else { return }

        var deleted = comments[index]
        deleted.deleted = true
        deleted.text = ""
        deleted.edited = false
        deleted.likedBy = []

        comments[index] = deleted
        loadedLikeIDs.remove(id)

        let validRoots = Set(roots.map { $0.id })

        replyLimits = replyLimits.filter {
            validRoots.contains($0.key)
        }

        for root in roots {
            let all = replies(for: root)

            let maxExtra = max(
                0,
                all.filter { !$0.isDeleted }.count
                    - previewCount(for: root, all: all)
            )

            if let limit = replyLimits[root.id] {
                replyLimits[root.id] = maxExtra == 0
                    ? nil
                    : min(limit, maxExtra)
            }
        }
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
              !comments[index].isDeleted, !isMine(comments[index]) else {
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

