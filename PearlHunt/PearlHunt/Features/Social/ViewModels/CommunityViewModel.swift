import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class F8CommunityViewModel {
    private let session: SessionStore

    init(session: SessionStore) {
        self.session = session
    }

    var selectedCommentPost: F8Post?
    var selectedTab = 0
    private(set) var posts: [F8Post] = []
    private var commentRevisions: [UUID: UUID] = [:]
    var friendIDs: Set<String> = []
    var blockedIDs: Set<String> = []
    var databaseBusy = false
    private(set) var postLikesBusy: Set<UUID> = []
    private var postLikesLoaded: Set<UUID> = []
    private var postLikeRevision: [UUID: UUID] = [:]
    var detailLikeError: String?
    var databaseError: String?

    var showSharePreview = false
    var showHighlight = false
    var optionsPostID: UUID?
    var editingPost: F8Post?
    var notice: String?
    var noticeID = UUID()

    var userID: String? {
        session.currentUser?.id
    }

    func isMine(_ post: F8Post) -> Bool {
        guard let userID else {
            return false
        }

        return post.authorID == userID
    }

    var visiblePosts: [F8Post] {
        posts.filter { post in

            if let authorID = post.authorID,
               blockedIDs.contains(authorID) || BlockList.shared.isBlocked(authorID) {
                return false
            }

            if post.tag == "Only me" && !isMine(post) {
                return false
            }

            if post.tag == "Friends only" && !isMine(post) {
                guard let authorID = post.authorID,
                      friendIDs.contains(authorID) else {
                    return false
                }
            }

            if post.reportCount >= f8ReportLimit {
                return isMine(post)
                    || (userID.map {
                        post.reports[$0] != nil
                    } ?? false)
            }

            return true
        }
    }

    func applyEditedPost(_ updated: F8Post) {
        guard let index = posts.firstIndex(where: { $0.id == updated.id }),
              isMine(posts[index]) else { return }

        posts[index].caption = updated.caption
        posts[index].tag = updated.tag
        posts[index].edited = updated.edited
        posts[index].highlightPhotoURLs = updated.highlightPhotoURLs
        showNotice("Changes saved.")
    }

    func comments(for postID: UUID) -> [F8Comment] {
        posts.first { $0.id == postID }?.commentEntries ?? []
    }

    func setComments(_ updated: [F8Comment], for postID: UUID) {
        commentRevisions[postID] = UUID()
        if let index = posts.firstIndex(where: { $0.id == postID }) {
            posts[index].commentEntries = updated
        }
    }

    func applyCommentBlock(_ uid: String) {
        blockedIDs.insert(uid)
        friendIDs.remove(uid)
        for index in posts.indices {
            posts[index].commentEntries.removeAll { $0.authorID == uid }
        }
    }

    // MARK: - Notifications

    func showNotice(_ message: String) {

        let id = UUID()

        noticeID = id
        notice = message

        Task { @MainActor in

            try? await Task.sleep(for: .seconds(4))

            if noticeID == id {
                notice = nil
            }
        }
    }

    // MARK: - Publish Post

    func publish(
        caption: String,
        visibility: String,
        entry: HobbyEntry,
        photos: [Data]
    ) async throws {

        guard !databaseBusy,
              let user = session.currentUser,
              let uid = user.id,
              user.role == .explorer,
              entry.userId == uid,
              caption.count <= f8TextLimit,
              photos.count <= 3,
              ["Public", "Friends only"].contains(visibility) else {

            throw F8HighlightPublishError.unavailable
        }

        databaseBusy = true
        defer { databaseBusy = false }

        var urls: [String] = []

        for photo in photos {
            urls.append(
                try await F8CommunityService.uploadPhoto(photo)
            )
        }

        guard userID == uid else {
            throw F8HighlightPublishError.unavailable
        }

        let post = F8Post(
            initials: user.initials,
            name: user.fullName,
            time: "Just now",
            tag: visibility,
            caption: caption,
            imageName: "ReviewVase",
            likes: 0,
            isHighlight: false,
            authorID: uid,
            activityTitle: entry.title,
            activityCategory: entry.category,
            activityPhotoURL: entry.photoURL,
            highlightPhotoURLs: urls.isEmpty ? nil : urls
        )

        try await F8CommunityService.savePost(post)

        guard userID == uid else { return }

        posts.insert(post, at: 0)
        selectedTab = 0

        showNotice("Shared! Your post is live.")
    }

    // MARK: - Publish Event Highlight

    @MainActor
    func publishHighlight(
        event: String,
        caption: String,
        photos: [Data]
    ) async throws {

        guard !databaseBusy,
              let user = session.currentUser,
              let uid = user.id,
              user.role == .host else {

            throw F8HighlightPublishError.unavailable
        }

        guard !event.isEmpty,
              !caption.isEmpty,
              caption.count <= f8HighlightLimit,
              (1...3).contains(photos.count) else {

            throw F8HighlightPublishError.invalid
        }

        databaseBusy = true

        defer { databaseBusy = false }

        var urls: [String] = []

        for photo in photos {

            let url = try await F8CommunityService.uploadPhoto(photo)
            urls.append(url)
        }

        guard userID == uid else {
            throw F8HighlightPublishError.unavailable
        }

        let post = F8Post(
            initials: user.initials,
            name: user.fullName,
            time: "Just now",
            tag: "Event highlight",
            caption: caption,
            imageName: "ReviewStore",
            likes: 0,
            isHighlight: true,
            authorID: uid,
            eventName: event,
            highlightPhotoURLs: urls
        )

        try await F8CommunityService.savePost(post)

        guard userID == uid else { return }

        posts.insert(post, at: 0)
        selectedTab = 0

        showNotice("Highlight published!")
    }

    // MARK: - Firestore

    @MainActor
    func loadMyPosts(preserveExisting: Bool = false) async -> Bool {
        postLikesLoaded.removeAll()
        if !preserveExisting {
            posts = []
            friendIDs = []
            blockedIDs = []
        }
        guard let uid = userID else { return false }
        BlockList.shared.start(uid: uid)
        databaseBusy = true
        defer { databaseBusy = false }
        do {
            let saved = try await F8CommunityService.ownPosts(uid: uid)
            guard !Task.isCancelled, userID == uid else { return false }
            if !preserveExisting {
                posts = saved.sorted { $0.createdAt > $1.createdAt }
            }

            let friendships = try await f8LoadFriendships(uid)

            guard !Task.isCancelled, userID == uid else { return false }

            friendIDs = Set(friendships
                .filter { $0.status == "accepted" }
                .map { $0.otherID(for: uid) }).subtracting(BlockList.shared.blockedIds)

            blockedIDs = Set(friendships
                .filter { $0.status == "blocked" }
                .map { $0.otherID(for: uid) })

            var friendPosts: [F8Post] = []

            for friendID in friendIDs {
                friendPosts.append(contentsOf:
                    try await F8CommunityService.friendsOnlyPosts(uid: friendID)
                )
            }

            let publicPosts = try await F8CommunityService.publicPosts()

            guard !Task.isCancelled, userID == uid else { return false }

            var combined: [UUID: F8Post] = [:]

            for post in saved + publicPosts + friendPosts {
                combined[post.id] = post
            }

            let feed = combined.values.filter { post in
                guard let authorID = post.authorID else {
                    return true
                }
                return !blockedIDs.contains(authorID) && !BlockList.shared.isBlocked(authorID)
            }.sorted {
                $0.createdAt > $1.createdAt
            }

            let previous = preserveExisting
                ? Dictionary(uniqueKeysWithValues: posts.map { ($0.id, $0) })
                : [:]
            postLikesLoaded.removeAll()
            posts = feed.map { value in
                var updated = value
                if let cached = previous[value.id] {
                    updated.likedBy = cached.likedBy
                    updated.commentEntries = cached.commentEntries
                    updated.reports = cached.reports
                    updated.remoteReportCount = cached.remoteReportCount
                }
                return updated
            }

            for post in feed {
                let revision = postLikeRevision[post.id]
                let likedBy = try await F8CommunityService.loadLikes(post.id)

                guard !Task.isCancelled, userID == uid else { return false }

                if !postLikesBusy.contains(post.id),
                   revision == postLikeRevision[post.id],
                   let index = posts.firstIndex(where: { $0.id == post.id }) {
                    posts[index].likedBy = likedBy
                    postLikesLoaded.insert(post.id)
                }

                let commentRevision = commentRevisions[post.id]
                let commentDocuments = try await F8CommunityService.loadCommentDocuments(post.id)

                let postStatus = try await f8ReadReports(
                    F8CommunityService.postReports(post.id),
                    uid: uid
                )

                guard !Task.isCancelled, userID == uid else { return false }

                if let index = posts.firstIndex(where: { $0.id == post.id }) {
                    posts[index].remoteReportCount = postStatus.0
                    posts[index].reports = postStatus.1
                }

                var savedComments: [F8Comment] = []

                for document in commentDocuments {
                    var comment = try document.data(as: F8Comment.self)

                    let status = try await f8ReadReports(
                        document.reference.collection("reports"),
                        uid: uid
                    )

                    comment.remoteReportCount = status.0
                    comment.reports = status.1
                    if let authorID = comment.authorID,
                       blockedIDs.contains(authorID) || BlockList.shared.isBlocked(authorID) {
                        continue
                    }

                    savedComments.append(comment)
                }

                guard !Task.isCancelled, userID == uid else { return false }

                if commentRevision == commentRevisions[post.id],
                   selectedCommentPost?.id != post.id,
                   let index = posts.firstIndex(where: { $0.id == post.id }) {
                    posts[index].commentEntries = savedComments.sorted {
                        $0.createdAt < $1.createdAt
                    }
                }
            }
            return !Task.isCancelled && userID == uid
        } catch {
            if !Task.isCancelled {
                databaseError = error.localizedDescription
            }
            return false
        }
    }

    private func storeMyPost(_ post: F8Post, message: String) {
        guard let uid = userID, post.authorID == uid, !databaseBusy else {
            databaseError = "Please wait and try again."
            return
        }
        databaseBusy = true
        Task { @MainActor in
            defer { databaseBusy = false }
            do {
                var stored = post
                stored.likedBy = []
                stored.commentEntries = []
                stored.reports = [:]
                stored.remoteReportCount = nil
                try await F8CommunityService.savePost(stored)
                guard userID == uid else { return }

                if let index = posts.firstIndex(where: { $0.id == post.id }) {
                    posts[index] = post
                } else {
                    posts.insert(post, at: 0)
                }
                selectedTab = 0
                showNotice(message)
            } catch {
                databaseError = error.localizedDescription
            }
        }
    }

    // MARK: - Like Post

    func toggleLike(_ id: UUID) {
        guard let uid = userID else {
            showPostLikeError("Please sign in first.", postID: id)
            return
        }
        guard let post = posts.first(where: { $0.id == id }),
              post.reportCount < f8ReportLimit else {
            showPostLikeError("This post is unavailable. Please try again.", postID: id)
            return
        }
        guard !postLikesBusy.contains(id) else { return }
        postLikesBusy.insert(id)
        postLikeRevision[id] = UUID()
        let known = postLikesLoaded.contains(id)

        Task { @MainActor in
            defer { postLikesBusy.remove(id) }
            do {
                var currentLikes = post.likedBy
                if !known {
                    currentLikes = try await F8CommunityService.loadLikes(id)
                }
                guard userID == uid else { return }
                let likedBy = try await F8CommunityService.setLike(id, uid: uid, liked: !currentLikes.contains(uid))
                guard userID == uid else { return }
                if let index = posts.firstIndex(where: { $0.id == id }) {
                    posts[index].likedBy = likedBy
                    postLikesLoaded.insert(id)
                }
            } catch {
                guard userID == uid else { return }
                postLikesLoaded.remove(id)
                showPostLikeError(error.localizedDescription, postID: id)
            }
        }
    }

    private func showPostLikeError(_ message: String, postID: UUID) {
        if selectedCommentPost?.id == postID {
            detailLikeError = message
        } else {
            databaseError = message
        }
    }

    // MARK: - Delete Post

    func deletePost(_ id: UUID) {

        guard let post = posts.first(
            where: { $0.id == id }
        ), isMine(post),
           let uid = userID else {
            return
        }

        optionsPostID = nil

        guard !databaseBusy else {
            databaseError = "Please wait and try again."
            return
        }

        databaseBusy = true

        Task { @MainActor in

            defer { databaseBusy = false }

            do {
                try await F8CommunityService.deletePost(id)

                guard userID == uid else { return }

                posts.removeAll { $0.id == id }

                showNotice("Post deleted.")

            } catch {
                databaseError = error.localizedDescription
            }
        }
    }

    // MARK: - Report Post

    func reportPost(
        _ id: UUID,
        reason: F8ReportReason?
    ) {

        guard let uid = userID,
              let index = posts.firstIndex(
                  where: { $0.id == id }
              ),
              !isMine(posts[index]) else {
            return
        }

        let post = posts[index]

        if post.authorID != nil {

            guard !databaseBusy else { return }

            databaseBusy = true
            optionsPostID = nil

            Task { @MainActor in
                defer { databaseBusy = false }

                do {
                    let collection = F8CommunityService.postReports(id)

                    try await f8WriteReport(
                        collection, uid: uid, reason: reason
                    )

                    let status = try await f8ReadReports(
                        collection, uid: uid
                    )

                    guard userID == uid,
                          let currentIndex = posts.firstIndex(
                            where: { $0.id == id }
                          ) else { return }

                    posts[currentIndex].remoteReportCount = status.0
                    posts[currentIndex].reports = status.1

                    showNotice(reason == nil
                        ? "Report cancelled."
                        : "Report submitted.")

                } catch {
                    databaseError = error.localizedDescription
                }
            }

            return
        }

        if let reason {

            guard posts[index].reports[uid] == nil else {
                return
            }

            posts[index].reports[uid] = reason

            showNotice("Report submitted.")

        } else {

            posts[index].reports.removeValue(forKey: uid)

            showNotice("Report cancelled.")
        }

        optionsPostID = nil
    }
}

