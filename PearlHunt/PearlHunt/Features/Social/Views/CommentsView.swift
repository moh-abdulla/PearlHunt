import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Comments View

struct F8CommentsView: View {
    let community: F8CommunityViewModel
    @Environment(SessionStore.self) private var session
    let post: F8Post
    @Binding var comments: [F8Comment]
    var onBlocked: (String) -> Void = { _ in }

    var body: some View {
        F8CommentsContent(session: session, community: community, post: post, comments: $comments, onBlocked: onBlocked)
    }
}

private struct F8CommentsContent: View {
    let community: F8CommunityViewModel
    @Environment(\.dismiss) private var dismiss
    let post: F8Post
    @State private var model: F8CommentsViewModel
    @FocusState private var inputFocused: Bool
    @State private var now = Date()
    @State private var pendingBlock: F8Comment?
    @State private var profileTarget: ProfileTarget?

    init(session: SessionStore, community: F8CommunityViewModel, post: F8Post, comments: Binding<[F8Comment]>, onBlocked: @escaping (String) -> Void) {
        self.community = community
        self.post = post
        _model = State(initialValue: F8CommentsViewModel(
            session: session, post: post, comments: comments, onBlocked: onBlocked
        ))
    }

    var body: some View {

        VStack(spacing: 0) {

            F8PageHeader(title: "Comments") {
                dismiss()
            }
            .padding(16)

            ScrollView {

                LazyVStack(alignment: .leading, spacing: 20) {

                    postSummary

                    Divider()
                    Text("\(model.commentCount) \(model.commentCount == 1 ? "comment" : "comments")")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(Color.phInk)

                    if let notice = model.notice {

                        Text(notice)
                            .font(.system(
                                size: 13,
                                weight: .medium
                            ))
                            .foregroundStyle(Color.green)
                    }

                    ForEach(model.roots) { comment in
                        thread(comment)
                    }

                    if model.commentCount == 0 {

                        Text(model.loadingComments ? "Loading comments..." :
                             model.commentsLoadFailed ? "Could not load comments. Pull down to retry." :
                             "No comments yet")
                            .font(.system(size: 14))
                            .foregroundStyle(Color.phInk2)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                    }
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await model.refreshComments() }

            commentInput
                .disabled(model.savingComment)
        }
        .phScreenBackground()
        .fullScreenCover(item: $profileTarget) { target in
            PublicProfileView(userId: target.id, fallbackName: target.name)
        }
        .task { await model.refreshComments() }
        .task {
            while !Task.isCancelled {
                now = Date()
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
        .confirmationDialog("Block this user?", isPresented: Binding(
            get: { pendingBlock != nil }, set: { if !$0 { pendingBlock = nil } }
        ), titleVisibility: .visible) {
            Button("Block user", role: .destructive) {
                if let comment = pendingBlock { model.blockUser(comment) }
                pendingBlock = nil
            }
            Button("Cancel", role: .cancel) { pendingBlock = nil }
        }
        .onChange(of: model.composerResetID) { _, _ in
            inputFocused = false
        }
        .alert("Comments", isPresented: Binding(
            get: { model.commentError != nil || community.detailLikeError != nil },
            set: { if !$0 { model.commentError = nil; community.detailLikeError = nil } }
        )) {
            Button("OK", role: .cancel) {
                model.commentError = nil
                community.detailLikeError = nil
            }
        } message: {
            Text(model.commentError ?? community.detailLikeError ?? "")
        }
        .overlay {

            if let id = model.optionsID,
               let comment = model.comments.first(
                   where: { $0.id == id }
               ) {

                F8ContentOptions(
                    content: "comment",
                    isMine: model.isMine(comment),
                    canReport: model.userID != nil,
                    alreadyReported: model.userID.map {
                        comment.reports[$0] != nil
                    } ?? false,
                    onClose: {
                        model.optionsID = nil
                    },
                    onEdit: {

                        model.optionsID = nil
                        guard model.canEdit(comment) else { return }
                        model.editingID = comment.id
                        model.replyingTo = nil
                        model.commentText = comment.text
                        inputFocused = true
                    },
                    onDelete: {

                        model.deleteComment(id)
                    },
                    onReport: { reason in

                        model.reportComment(
                            id,
                            reason: reason
                        )
                    },
                    canEdit: model.canEdit(comment, now: now),
                    onBlock: !model.isMine(comment) && model.userID != nil && comment.authorID != nil
                        ? { model.optionsID = nil; pendingBlock = comment } : nil
                )
            }
        }
    }

    private var currentPost: F8Post {
        community.posts.first { $0.id == post.id } ?? post
    }

    private func target(_ uid: String?, _ name: String) -> ProfileTarget? {
        guard let uid, !uid.isEmpty, !BlockList.shared.isBlocked(uid) else { return nil }
        return ProfileTarget(id: uid, name: name)
    }

    private func replyProfileTarget(_ comment: F8Comment) -> ProfileTarget? {
        guard let id = comment.replyToID ?? model.parentMap[comment.id],
              let parent = model.comments.first(where: { $0.id == id }),
              !parent.isDeleted, parent.reportCount < f8ReportLimit else { return nil }
        return target(parent.authorID, parent.authorName)
    }

    // MARK: - Post Summary

    private var postSummary: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Button {
                    profileTarget = target(post.authorID, post.name)
                } label: {
                    HStack(spacing: 10) {
                        avatar(post.initials, size: 40)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(post.name).font(.system(size: 16, weight: .bold))
                            Text(F8CommentThreadLogic.postTimestamp(post.createdAt, now: now) + (post.edited ? " · Edited" : ""))
                                .font(.system(size: 12)).foregroundStyle(Color.phInk2)
                        }
                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(post.authorID == nil)
                .accessibilityLabel("View profile of " + post.name)

                Text(post.tag).font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(post.isHighlight ? Color.white : Color.phInk2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        post.isHighlight ? Color.phBrand : Color.phSand,
                        in: RoundedRectangle(cornerRadius: 5)
                    )
            }
            if let title = post.activityTitle, !title.isEmpty {
                Text(title).font(.phHeadline)
            }
            if !post.caption.isEmpty {
                Text(post.caption).font(.system(size: 15))
                    .fixedSize(horizontal: false, vertical: true)
            }
            postPhotos
            F8PostLikeButton(
                count: currentPost.likes + currentPost.likedBy.count,
                liked: community.userID.map { currentPost.likedBy.contains($0) } ?? false,
                busy: community.postLikesBusy.contains(post.id),
                action: { community.toggleLike(post.id) }
            )
            if let event = post.eventName {
                Label("From event: \(event)", systemImage: "calendar")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
            }
        }
        .foregroundStyle(Color.phInk)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.phLine).allowsHitTesting(false))
    }

    @ViewBuilder private var postPhotos: some View {
        if post.activityPhotoURL != nil ||
            !(post.highlightPhotoURLs ?? []).isEmpty ||
            !post.photos.isEmpty || post.activityCategory != nil {
            F8PostMediaGallery(post: post, detail: true)
        }
    }

    private func avatar(_ initials: String, size: CGFloat) -> some View {
        Text(initials)
            .font(.system(size: size * 0.33, weight: .bold))
            .foregroundStyle(Color.phBrand)
            .frame(width: size, height: size)
            .background(Color.phBrand.opacity(0.10), in: Circle())
    }

    private func initials(_ name: String) -> String {
        name.split(separator: " ").prefix(2).map { String($0.prefix(1)) }.joined().uppercased()
    }

    private func thread(_ root: F8Comment) -> some View {
        let all = model.replies(for: root)
        let shown = model.shownReplies(for: root, all: all)
        let remaining = all.filter { !$0.isDeleted }.count - shown.filter { !$0.isDeleted }.count
        let expanded = shown.filter { !$0.isDeleted }.count > model.previewCount(for: root, all: all)
        return VStack(alignment: .leading, spacing: 14) {
            commentRow(root, rootID: root.id, isReply: false, hasChildren: false)
            VStack(alignment: .leading, spacing: 14) {
                ForEach(shown) { reply in
                    commentRow(
                        reply,
                        rootID: root.id,
                        isReply: true,
                        hasChildren: all.contains {
                            model.isDirectReply($0, to: reply.id)
                        }
                    )
                    .overlay(alignment: .topLeading) {
                        if all.contains(where: {
                            model.isDirectReply($0, to: reply.id)
                        }) {
                            GeometryReader { geometry in

                                let avatarSize: CGFloat = 28
                                let rowPadding: CGFloat = 5
                                let rowSpacing: CGFloat = 14
                                let gap: CGFloat = 6

                                let startY = rowPadding
                                    + avatarSize
                                    + gap

                                let endY = geometry.size.height
                                    + rowSpacing
                                    + rowPadding
                                    - gap

                                Rectangle()
                                    .fill(Color.phInk2.opacity(0.28))
                                    .frame(
                                        width: 1,
                                        height: max(0, endY - startY)
                                    )
                                    .offset(
                                        x: 51.5,
                                        y: startY
                                    )
                            }
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        }
                    }
                }
                if remaining > 0 || expanded {
                    HStack(spacing: 12) {
                        Rectangle().fill(Color.phInk2.opacity(0.28)).frame(width: 24, height: 1)
                        if remaining > 0 {
                            Button {
                                model.showMore(root.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Text(expanded ? "View \(remaining) more" : "View \(remaining) \(remaining == 1 ? "reply" : "replies")")
                                    Image(systemName: "chevron.down").font(.system(size: 10))
                                }
                            }.buttonStyle(.plain)
                        }
                        if expanded {
                            Button {
                                model.hideReplies(root.id)
                            } label: {
                                HStack(spacing: 4) {
                                    Text("Hide")
                                    Image(systemName: "chevron.up").font(.system(size: 10))
                                }
                            }.buttonStyle(.plain)
                        }
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.phBrand)
                    .padding(.leading, 38)
                }
            }
        }
    }

    private func startReply(_ comment: F8Comment) {
        guard !comment.isDeleted, model.userID != nil, comment.reportCount < f8ReportLimit, !model.savingComment else { return }
        model.replyingTo = comment
        model.editingID = nil
        model.commentText = ""
        inputFocused = true
    }

    private func openOptions(_ comment: F8Comment) {
        guard !comment.isDeleted else { return }
        inputFocused = false
        model.optionsID = comment.id
    }

    @ViewBuilder
    private func commentRow(_ comment: F8Comment, rootID: UUID, isReply: Bool, hasChildren: Bool) -> some View {
        if comment.isDeleted {
            HStack(alignment: .top, spacing: 10) {

                VStack(spacing: 4) {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: isReply ? 28 : 38))
                        .foregroundStyle(Color.phInk2.opacity(0.65))

                    if hasChildren {
                        Color.clear.frame(width: 1, height: 30)
                    }
                }
                .frame(width: isReply ? 28 : 38)

                Text("Comment deleted")
                    .font(.system(size: 14))
                    .italic()
                    .foregroundStyle(Color.phInk2)

                Spacer(minLength: 0)
            }
            .padding(.leading, isReply ? 38 : 0)
            .padding(.vertical, 5)

        } else {
            activeCommentRow(
                comment,
                rootID: rootID,
                isReply: isReply,
                hasChildren: hasChildren
            )
        }
    }

    private func activeCommentRow(_ comment: F8Comment, rootID: UUID, isReply: Bool, hasChildren: Bool) -> some View {
        let size: CGFloat = isReply ? 28 : 38
        return HStack(alignment: .top, spacing: 10) {
            VStack(spacing: 4) {
                avatar(initials(comment.authorName), size: size)
                    .f8ProfileHit(target(comment.authorID, comment.authorName))

                if hasChildren {
                    Color.clear.frame(width: 1, height: 30)
                }
            }
            .frame(width: size)
            VStack(alignment: .leading, spacing: 6) {
                if comment.reportCount >= f8ReportLimit {
                    Text(comment.authorName).font(.system(size: 14, weight: .semibold))
                    Text("Hidden while under review").font(.system(size: 13)).foregroundStyle(Color.phInk2)
                    if let uid = model.userID, comment.reports[uid] != nil {
                        Button("Cancel report") { model.reportComment(comment.id, reason: nil) }
                            .font(.system(size: 12)).foregroundStyle(Color.phBrand)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 4) {
                            Text(comment.authorName).font(.system(size: 14, weight: .semibold))
                                .f8ProfileHit(target(comment.authorID, comment.authorName))
                            if model.isCreator(comment) {
                                Text("Creator").font(.system(size: 11, weight: .semibold)).foregroundStyle(Color.phBrand)
                            }
                            if !model.isDirectReply(comment, to: rootID), let name = model.replyTargetName(comment) {
                                Image(systemName: "triangle.fill").rotationEffect(.degrees(90))
                                    .font(.system(size: 6)).foregroundStyle(Color.phInk2)
                                if name == "Deleted comment" {
                                    Text("Deleted")
                                        .font(.system(size: 11))
                                        .foregroundStyle(Color.phInk2)
                                        .lineLimit(1)
                                } else {
                                    Text(name)
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.phInk2)
                                        .f8ProfileHit(replyProfileTarget(comment))
                                }
                            }
                        }
                        .lineLimit(2)
                        Text(comment.text).font(.system(size: 14))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)


                    HStack(spacing: 6) {
                        Text(F8CommentThreadLogic.timestamp(comment.createdAt, now: now))
                        if comment.edited { Text("· Edited") }
                        Text("Reply")
                        if model.creatorLiked(comment) {
                            avatar(post.initials, size: 19)
                                .overlay(alignment: .bottomTrailing) {
                                    Image(systemName: "heart.fill").font(.system(size: 9))
                                        .foregroundStyle(Color.phBrand)
                                        .background(Color.phSurface, in: Circle())
                                        .offset(x: 3, y: 2)
                                }.accessibilityLabel("Liked by creator")
                                .f8ProfileHit(target(post.authorID, post.name))
                        }
                        Spacer(minLength: 0)
                    }.font(.system(size: 12)).foregroundStyle(Color.phInk2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .foregroundStyle(Color.phInk)
        .padding(.leading, isReply ? 58 : 20)
        .padding(.trailing, comment.reportCount < f8ReportLimit ? 96 : 20)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .overlayPreferenceValue(F8ProfileHitKey.self) { hits in
            GeometryReader { proxy in
                if comment.reportCount < f8ReportLimit {
                    F8CommentTouchSurface(
                        tint: UIColor(Color.phInk2).withAlphaComponent(0.14),
                        onReply: { startReply(comment) },
                        onOptions: { openOptions(comment) },
                        profileHits: hits.map {
                            F8ResolvedProfileHit(target: $0.target, rect: proxy[$0.bounds])
                        },
                        onProfile: { profileTarget = $0 }
                    )
                    .accessibilityHidden(true)
                }
            }
        }
        .overlay(alignment: .topTrailing) {
            HStack(spacing: 4) {
            if comment.reportCount < f8ReportLimit {
                Button { model.toggleLike(comment) } label: {
                    HStack(spacing: 3) {
                        Image(systemName: model.liked(comment) ? "heart.fill" : "heart")
                        Text("\(comment.likedBy?.count ?? 0)").font(.system(size: 12))
                    }
                    .foregroundStyle(model.liked(comment) ? Color.phBrand : Color.phInk2)
                    .frame(minHeight: 44)
                }.buttonStyle(.plain)
                    .disabled(!model.canLike(comment))
                    .accessibilityLabel(model.liked(comment) ? "Unlike comment" : "Like comment")
                Button { openOptions(comment) } label: {
                    Image(systemName: "ellipsis").foregroundStyle(Color.phInk)
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("Comment options")
            }
            }
            .padding(.trailing, 20)
            .padding(.top, 5)
        }
        .accessibilityAction(named: Text("View profile")) {
            if comment.reportCount < f8ReportLimit {
                profileTarget = target(comment.authorID, comment.authorName)
            }
        }
        .accessibilityAction(named: Text("Reply")) {
            startReply(comment)
        }
        .accessibilityAction(named: Text("Options")) {
            if comment.reportCount < f8ReportLimit {
                openOptions(comment)
            }
        }
        .padding(.horizontal, -20)
    }

    // MARK: - Comment Input

    private var commentInput: some View {

        VStack(alignment: .trailing, spacing: 8) {

            if model.editingID != nil || model.replyingTo != nil {

                HStack {

                    Text(
                        model.editingID != nil
                        ? "Editing comment"
                        : "Replying to \(model.replyingTo?.authorName ?? "")"
                    )
                    .font(.system(
                        size: 13,
                        weight: .medium
                    ))
                    .foregroundStyle(Color.phInk2)

                    Spacer()

                    Button {

                        model.resetComposer()

                    } label: {

                        Image(systemName: "xmark.circle")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.phInk2)
                }
            }

            if model.commentText.count > f8CommentLimit {

                Label(
                    "Comments can be up to \(f8CommentLimit) characters.",
                    systemImage: "exclamationmark.triangle"
                )
                .font(.system(size: 12))
                .foregroundStyle(Color.phBrand)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
            }

            HStack(spacing: 10) {

                TextField(
                    "Write a comment...",
                    text: $model.commentText,
                    axis: .vertical
                )
                .focused($inputFocused)
                .lineLimit(1...4)
                .padding(12)
                .background(
                    Color.phSurface,
                    in: RoundedRectangle(
                        cornerRadius: 20
                    )
                )
                .overlay {

                    RoundedRectangle(cornerRadius: 20)
                        .strokeBorder(
                            model.commentText.count > f8CommentLimit
                            ? Color.phBrand
                            : Color.phLine
                        )
                }

                Button(action: model.publishComment) {

                    Text(
                        model.editingID != nil
                        ? "Save"
                        : "Post"
                    )
                    .font(.system(
                        size: 14,
                        weight: .semibold
                    ))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .background(
                        Color.phBrand,
                        in: RoundedRectangle(
                            cornerRadius: 10
                        )
                    )
                }
                .buttonStyle(.plain)
                .disabled(!model.canPost)
                .opacity(model.canPost ? 1 : 0.5)
            }

            Text(
                "\(model.commentText.count) / \(f8CommentLimit)"
            )
            .font(.system(size: 12))
            .foregroundStyle(
                model.commentText.count > f8CommentLimit
                ? Color.phBrand
                : Color.phInk2
            )
        }
        .padding(20)
        .background(Color.phSurface)
    }

}



private struct F8ProfileHit {
    let target: ProfileTarget
    let bounds: Anchor<CGRect>
}
private struct F8ProfileHitKey: PreferenceKey {
    nonisolated static var defaultValue: [F8ProfileHit] { [] }
    nonisolated static func reduce(value: inout [F8ProfileHit], nextValue: () -> [F8ProfileHit]) {
        value.append(contentsOf: nextValue())
    }
}
private struct F8ResolvedProfileHit {
    let target: ProfileTarget
    let rect: CGRect
}
private extension View {
    func f8ProfileHit(_ target: ProfileTarget?) -> some View {
        anchorPreference(key: F8ProfileHitKey.self, value: .bounds) { bounds in
            target.map { [F8ProfileHit(target: $0, bounds: bounds)] } ?? []
        }
    }
}
private struct F8CommentTouchSurface: UIViewRepresentable {
    let tint: UIColor
    let onReply: () -> Void
    let onOptions: () -> Void
    let profileHits: [F8ResolvedProfileHit]
    let onProfile: (ProfileTarget) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false

        let tap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.tapped(_:))
        )

        let hold = UILongPressGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.held(_:))
        )

        hold.minimumPressDuration = 0.5
        hold.allowableMovement = 10

        tap.require(toFail: hold)

        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(hold)

        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
    }

    @MainActor
    final class Coordinator: NSObject {
        var parent: F8CommentTouchSurface

        init(_ parent: F8CommentTouchSurface) {
            self.parent = parent
        }

        @objc func tapped(_ gesture: UITapGestureRecognizer) {
            guard let view = gesture.view,
                  gesture.state == .ended else { return }

            view.backgroundColor = parent.tint

            UIView.animate(withDuration: 0.16) {
                view.backgroundColor = .clear
            }

            let point = gesture.location(in: view)
            if let hit = parent.profileHits.first(where: { $0.rect.contains(point) }) {
                parent.onProfile(hit.target)
            } else {
                parent.onReply()
            }
        }

        @objc func held(_ gesture: UILongPressGestureRecognizer) {
            guard let view = gesture.view else { return }

            switch gesture.state {
            case .began:
                view.backgroundColor = parent.tint

            case .ended:
                view.backgroundColor = .clear
                parent.onOptions()

            case .cancelled, .failed:
                view.backgroundColor = .clear

            default:
                break
            }
        }
    }
}
