import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Social Models

private enum F8ReportReason: String, CaseIterable {
    case spam = "Spam or advertising"
    case offensive = "Offensive or abusive"
    case fake = "Fake or misleading"
    case other = "Other"
}

private struct F8Comment: Identifiable {
    let id = UUID()
    var authorName: String
    var text: String
    var createdAt: Date = .now
    var authorID: String? = nil
    var edited = false
    var replyToName: String? = nil
    var reports: [String: F8ReportReason] = [:]
}

private struct F8Post: Identifiable {
    let id = UUID()
    var initials: String
    var name: String
    var time: String
    var tag: String
    var caption: String
    var imageName: String
    var likes: Int
    var isHighlight: Bool
    var commentEntries: [F8Comment] = []
    var authorID: String? = nil
    var edited = false
    var likedBy: Set<String> = []
    var reports: [String: F8ReportReason] = [:]
    var eventName: String? = nil
    var photos: [Data] = []

    static let samples: [F8Post] = [
        F8Post(
            initials: "SA",
            name: "Sara Ahmed",
            time: "Just now",
            tag: "Public",
            caption: "Made my first bowl!",
            imageName: "ReviewVase",
            likes: 0,
            isHighlight: false,
            commentEntries: [
                F8Comment(
                    authorName: "Layla K.",
                    text: "Looks amazing! Which studio was this?",
                    createdAt: Date().addingTimeInterval(-3600)
                ),
                F8Comment(
                    authorName: "Noor A.",
                    text: "Going next weekend with my sister!",
                    createdAt: Date().addingTimeInterval(-2400)
                ),
                F8Comment(
                    authorName: "Yusuf H.",
                    text: "Clay Studio is great — try the glazing class next.",
                    createdAt: Date().addingTimeInterval(-720)
                )
            ]
        ),
        F8Post(
            initials: "SC",
            name: "Saar Community Hub",
            time: "2 h",
            tag: "Event highlight",
            caption: "Saar Craft Market was a hit — thanks to everyone who came!",
            imageName: "ReviewStore",
            likes: 24,
            isHighlight: true,
            eventName: "Saar Craft Market · 8 Nov"
        )
    ]
}

private let f8ReportLimit = 5
private let f8TextLimit = 500
private let f8CommentLimit = 200
private let f8HighlightLimit = 300

// MARK: - Community Home

struct SocialHomeView: View {

    @Environment(SessionStore.self) private var session

    @State private var selectedCommentPost: F8Post?
    @State private var selectedTab = 0
    @State private var posts = F8Post.samples
    @State private var showSharePreview = false
    @State private var showHighlight = false
    @State private var optionsPostID: UUID?
    @State private var editingPost: F8Post?
    @State private var notice: String?
    @State private var noticeID = UUID()

    private var userID: String? {
        session.currentUser?.id
    }

    private func isMine(_ post: F8Post) -> Bool {
        guard let userID else {
            return false
        }

        return post.authorID == userID
    }

    private var visiblePosts: [F8Post] {
        posts.filter { post in

            if ["Friends only", "Only me"].contains(post.tag)
                && !isMine(post) {
                return false
            }

            if post.reports.count >= f8ReportLimit {
                return isMine(post)
                    || (userID.map {
                        post.reports[$0] != nil
                    } ?? false)
            }

            return true
        }
    }

    var body: some View {

        VStack(spacing: 16) {

            header

            tabSelector
                .padding(.horizontal, 20)

            if selectedTab == 0 {

                ScrollView {

                    VStack(spacing: 14) {

                        if let notice {

                            Label(
                                notice,
                                systemImage: "checkmark.circle"
                            )
                            .font(.system(
                                size: 14,
                                weight: .semibold
                            ))
                            .foregroundStyle(Color.green)
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )
                            .padding(12)
                            .background(
                                Color.green.opacity(0.10),
                                in: RoundedRectangle(
                                    cornerRadius: 13
                                )
                            )
                        }

                        ForEach(visiblePosts) { post in
                            postRow(post)
                        }

                        if visiblePosts.isEmpty {

                            Text("No posts yet")
                                .foregroundStyle(Color.phInk2)
                                .padding(.top, 24)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 20)
                }
                .scrollIndicators(.hidden)

            } else {

                MessagingHomeView()
            }
        }
        .padding(.top, 8)
        .phScreenBackground()
        .toolbar(
            optionsPostID == nil ? .visible : .hidden,
            for: .tabBar
        )
        .toolbarBackground(Color.phSurface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .overlay {

            if let id = optionsPostID,
               let post = posts.first(
                   where: { $0.id == id }
               ) {

                F8ContentOptions(
                    content: "post",
                    isMine: isMine(post),
                    canReport: userID != nil,
                    alreadyReported: userID.map {
                        post.reports[$0] != nil
                    } ?? false,
                    onClose: {
                        optionsPostID = nil
                    },
                    onEdit: {
                        optionsPostID = nil
                        editingPost = post
                    },
                    onDelete: {
                        deletePost(id)
                    },
                    onReport: { reason in
                        reportPost(id, reason: reason)
                    }
                )
            }
        }
        .fullScreenCover(
            isPresented: $showSharePreview
        ) {

            F8SharePreview { caption, visibility in

                publish(
                    caption: caption,
                    visibility: visibility
                )
            }
        }
        .fullScreenCover(
            isPresented: $showHighlight
        ) {

            F8HighlightView { event, caption, photos in

                publish(
                    caption: caption,
                    visibility: "Event highlight",
                    event: event,
                    photos: photos
                )
            }
        }
        .fullScreenCover(
            item: $editingPost
        ) { post in

            F8EditPostView(post: post) {
                caption, visibility in

                guard let index = posts.firstIndex(
                    where: { $0.id == post.id }
                ),
                isMine(posts[index]) else {
                    return
                }

                if posts[index].caption != caption
                    || posts[index].tag != visibility {

                    posts[index].caption = caption

                    if !posts[index].isHighlight {
                        posts[index].tag = visibility
                    }

                    posts[index].edited = true

                    showNotice("Changes saved.")
                }
            }
        }
        .fullScreenCover(
            item: $selectedCommentPost
        ) { post in

            F8CommentsView(
                post: post,
                comments: Binding(
                    get: {
                        posts.first {
                            $0.id == post.id
                        }?.commentEntries ?? []
                    },
                    set: { updated in

                        if let index = posts.firstIndex(
                            where: { $0.id == post.id }
                        ) {
                            posts[index].commentEntries = updated
                        }
                    }
                )
            )
        }
    }

    // MARK: - Header

    private var header: some View {

        HStack {

            Text("Community")
                .font(.system(
                    size: 22,
                    weight: .bold
                ))
                .foregroundStyle(Color.phInk)

            Spacer()

            Button {

                if session.currentUser?.role == .host {
                    showHighlight = true
                } else {
                    showSharePreview = true
                }

            } label: {

                Image(systemName: "plus")
                    .font(.system(size: 19))
                    .foregroundStyle(Color.phInk)
                    .frame(width: 44, height: 44)
                    .background(
                        Color.phSurface,
                        in: Circle()
                    )
                    .overlay {

                        Circle()
                            .strokeBorder(
                                Color.phLine,
                                lineWidth: 1
                            )
                    }
            }
            .buttonStyle(.plain)
            .disabled(
                session.currentUser?.role != .explorer
                && session.currentUser?.role != .host
            )
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Feed and Messages

    private var tabSelector: some View {

        HStack(spacing: 4) {

            tabButton("Feed", index: 0)

            tabButton("Messages", index: 1)
        }
        .padding(4)
        .background(
            Color.phSand,
            in: RoundedRectangle(cornerRadius: 13)
        )
    }

    private func tabButton(
        _ title: String,
        index: Int
    ) -> some View {

        Button {

            selectedTab = index

        } label: {

            Text(title)
                .font(.system(
                    size: 14,
                    weight: .semibold
                ))
                .foregroundStyle(
                    selectedTab == index
                    ? Color.phInk
                    : Color.phInk2
                )
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background {

                    if selectedTab == index {

                        RoundedRectangle(cornerRadius: 9)
                            .fill(Color.phSurface)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Post Row

    @ViewBuilder
    private func postRow(
        _ post: F8Post
    ) -> some View {

        if post.reports.count >= f8ReportLimit {

            VStack(alignment: .leading, spacing: 10) {

                Label(
                    "Hidden while under review",
                    systemImage: "shield"
                )
                .font(.system(
                    size: 15,
                    weight: .semibold
                ))

                Text(
                    "This post has been reported and is awaiting moderation."
                )
                .font(.system(size: 13))
                .foregroundStyle(Color.phInk2)

                if isMine(post) {

                    Button("Post options") {
                        optionsPostID = post.id
                    }
                    .foregroundStyle(Color.phBrand)
                }

                if let userID,
                   post.reports[userID] != nil {

                    Button("Cancel report") {
                        reportPost(post.id, reason: nil)
                    }
                    .foregroundStyle(Color.phBrand)
                }
            }
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
            .padding(14)
            .background(
                Color.phSand,
                in: RoundedRectangle(cornerRadius: 14)
            )

        } else {

            F8PostCard(
                post: post,
                liked: userID.map {
                    post.likedBy.contains($0)
                } ?? false,
                onLike: {
                    toggleLike(post.id)
                },
                onComment: {
                    selectedCommentPost = post
                },
                onOptions: {
                    optionsPostID = post.id
                }
            )
        }
    }

    // MARK: - Notifications

    private func showNotice(_ message: String) {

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

    private func publish(
        caption: String,
        visibility: String,
        event: String? = nil,
        photos: [Data] = []
    ) {

        guard let user = session.currentUser,
              let uid = user.id,
              caption.count <= f8TextLimit else {
            return
        }

        guard event == nil
                ? user.role == .explorer
                : user.role == .host else {
            return
        }

        let initials = user.fullName
            .split(separator: " ")
            .prefix(2)
            .map {
                String($0.prefix(1))
            }
            .joined()
            .uppercased()

        let post = F8Post(
            initials: initials,
            name: user.fullName,
            time: "Just now",
            tag: visibility,
            caption: caption,
            imageName: event == nil
                ? "ReviewVase"
                : "ReviewStore",
            likes: 0,
            isHighlight: event != nil,
            authorID: uid,
            eventName: event,
            photos: photos
        )

        posts.insert(post, at: 0)

        selectedTab = 0

        showNotice("Shared! Your post is live.")
    }

    // MARK: - Like Post

    private func toggleLike(_ id: UUID) {

        guard let uid = userID,
              let index = posts.firstIndex(
                  where: { $0.id == id }
              ),
              posts[index].reports.count < f8ReportLimit else {
            return
        }

        if posts[index].likedBy.contains(uid) {

            posts[index].likedBy.remove(uid)

        } else {

            posts[index].likedBy.insert(uid)
        }
    }

    // MARK: - Delete Post

    private func deletePost(_ id: UUID) {

        guard let post = posts.first(
            where: { $0.id == id }
        ),
        isMine(post) else {
            return
        }

        optionsPostID = nil

        posts.removeAll {
            $0.id == id
        }

        showNotice("Post deleted.")
    }

    // MARK: - Report Post

    private func reportPost(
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

// MARK: - Community Post Card

private struct F8PostCard: View {

    let post: F8Post
    let liked: Bool
    let onLike: () -> Void
    let onComment: () -> Void
    let onOptions: () -> Void

    private var commentCount: Int {

        post.commentEntries.filter {
            $0.reports.count < f8ReportLimit
        }.count
    }

    var body: some View {

        VStack(alignment: .leading, spacing: 12) {

            HStack(spacing: 10) {

                Text(post.initials)
                    .font(.system(
                        size: 12,
                        weight: .bold
                    ))
                    .foregroundStyle(
                        post.isHighlight
                        ? Color.teal
                        : Color.phBrand
                    )
                    .frame(width: 38, height: 38)
                    .background(
                        (
                            post.isHighlight
                            ? Color.teal
                            : Color.phBrand
                        )
                        .opacity(0.12),
                        in: Circle()
                    )

                VStack(alignment: .leading, spacing: 3) {

                    Text(post.name)
                        .font(.system(
                            size: 14,
                            weight: .semibold
                        ))
                        .foregroundStyle(Color.phInk)
                        .lineLimit(1)

                    Text(
                        post.time
                        + (post.edited ? " · Edited" : "")
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phInk2)
                }

                Spacer(minLength: 4)

                Text(post.tag)
                    .font(.system(
                        size: 11,
                        weight: .semibold
                    ))
                    .foregroundStyle(
                        post.isHighlight
                        ? Color.white
                        : Color.phInk2
                    )
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(
                        post.isHighlight
                        ? Color.phBrand
                        : Color.phSand,
                        in: RoundedRectangle(
                            cornerRadius: 5
                        )
                    )

                Button(action: onOptions) {

                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.phInk)
                        .frame(width: 34, height: 38)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Post options")
            }

            F8PostImage(post: post)

            if !post.caption.isEmpty {

                Text(post.caption)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.phInk)
            }

            if let event = post.eventName {

                Label(
                    "From event: \(event)",
                    systemImage: "calendar"
                )
                .font(.system(size: 12))
                .foregroundStyle(Color.phInk2)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .padding(10)
                .background(
                    Color.phSand,
                    in: RoundedRectangle(
                        cornerRadius: 8
                    )
                )
            }

            HStack(spacing: 20) {

                Button(action: onLike) {

                    Label(
                        "\(post.likes + post.likedBy.count)",
                        systemImage: liked
                            ? "heart.fill"
                            : "heart"
                    )
                    .foregroundStyle(
                        liked
                        ? Color.phBrand
                        : Color.phInk
                    )
                    .font(.system(size: 13))
                }
                .buttonStyle(.plain)

                Button(action: onComment) {

                    Label(
                        commentCount == 0
                        ? "Comment"
                        : "\(commentCount) "
                            + (
                                commentCount == 1
                                ? "comment"
                                : "comments"
                            ),
                        systemImage: "bubble.left"
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(
            Color.phSurface,
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(
                    Color.phLine,
                    lineWidth: 1
                )
        }
        .shadow(
            color: .black.opacity(0.06),
            radius: 5,
            y: 3
        )
    }
}

// MARK: - Post Image

private struct F8PostImage: View {

    let post: F8Post

    var body: some View {

        if !post.photos.isEmpty {

            ScrollView(.horizontal) {

                HStack(spacing: 8) {

                    ForEach(
                        post.photos.indices,
                        id: \.self
                    ) { index in

                        if let image = UIImage(
                            data: post.photos[index]
                        ) {

                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(
                                    width: 260,
                                    height: 150
                                )
                                .clipped()
                                .clipShape(
                                    RoundedRectangle(
                                        cornerRadius: 14
                                    )
                                )
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(height: 150)

        } else {

            ZStack {

                LinearGradient(
                    colors: [
                        post.isHighlight
                        ? Color(
                            red: 0.98,
                            green: 0.88,
                            blue: 0.73
                        )
                        : Color(
                            red: 0.97,
                            green: 0.85,
                            blue: 0.75
                        ),

                        post.isHighlight
                        ? Color(
                            red: 0.89,
                            green: 0.65,
                            blue: 0.42
                        )
                        : Color(
                            red: 0.88,
                            green: 0.64,
                            blue: 0.47
                        )
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(.white.opacity(0.38))
                    .frame(width: 86, height: 86)

                Image(post.imageName)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 38, height: 38)
                    .foregroundStyle(
                        Color(
                            red: 0.50,
                            green: 0.25,
                            blue: 0.13
                        )
                    )
            }
            .frame(height: 150)
            .frame(maxWidth: .infinity)
            .clipShape(
                RoundedRectangle(cornerRadius: 14)
            )
        }
    }
}

// MARK: - Post and Comment Options

private struct F8ContentOptions: View {

    let content: String
    let isMine: Bool
    let canReport: Bool
    let alreadyReported: Bool

    let onClose: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onReport: (F8ReportReason?) -> Void

    private enum Stage {
        case options
        case delete
        case report
    }

    @State private var stage: Stage = .options
    @State private var reason: F8ReportReason = .offensive

    var body: some View {

        ZStack(
            alignment: stage == .delete
            ? .center
            : .bottom
        ) {

            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            if stage == .delete {

                deleteConfirmation

            } else {

                optionsPanel
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .ignoresSafeArea(edges: .bottom)
    }

    // MARK: - Delete Confirmation

    private var deleteConfirmation: some View {

        VStack(spacing: 16) {

            Image(systemName: "exclamationmark.circle")
                .font(.system(size: 30))
                .foregroundStyle(Color.phBrand)

            Text("Delete \(content)?")
                .font(.system(
                    size: 20,
                    weight: .semibold
                ))

            Text(
                "Are you sure you want to delete this \(content)?"
            )
            .font(.system(size: 14))
            .foregroundStyle(Color.phInk2)
            .multilineTextAlignment(.center)

            F8ActionButton(
                title: "Delete",
                action: onDelete
            )

            F8ActionButton(
                title: "Cancel",
                primary: false,
                action: onClose
            )
        }
        .foregroundStyle(Color.phInk)
        .padding(24)
        .frame(maxWidth: 340)
        .background(
            Color.phSurface,
            in: RoundedRectangle(cornerRadius: 24)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 24)
                .strokeBorder(Color.phLine)
        }
        .padding(.horizontal, 24)
    }

    // MARK: - Bottom Sheet

    private var optionsPanel: some View {

        VStack(alignment: .leading, spacing: 14) {

            Capsule()
                .fill(Color.phLine)
                .frame(width: 40, height: 5)
                .frame(maxWidth: .infinity)

            HStack {

                Text(
                    stage == .report
                    ? "Report this \(content)"
                    : (
                        isMine
                        ? "Your \(content)"
                        : "\(content.capitalized) options"
                    )
                )
                .font(.system(
                    size: 20,
                    weight: .semibold
                ))
                .foregroundStyle(Color.phInk)

                Spacer()

                Button(action: onClose) {

                    Image(systemName: "xmark")
                        .font(.system(
                            size: 15,
                            weight: .semibold
                        ))
                        .foregroundStyle(Color.phInk)
                        .frame(width: 34, height: 34)
                        .background(
                            Color.phSand,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
            }

            if stage == .report {

                Text(
                    "Why is this \(content) inappropriate? Select a reason below."
                )
                .font(.system(size: 14))
                .foregroundStyle(Color.phInk2)

                ForEach(
                    F8ReportReason.allCases,
                    id: \.self
                ) { item in

                    Button {

                        reason = item

                    } label: {

                        HStack(spacing: 12) {

                            Circle()
                                .strokeBorder(
                                    reason == item
                                    ? Color.phBrand
                                    : Color.phInk2,
                                    lineWidth: reason == item
                                    ? 7
                                    : 1
                                )
                                .frame(
                                    width: 24,
                                    height: 24
                                )

                            Text(item.rawValue)
                                .foregroundStyle(Color.phInk)

                            Spacer()
                        }
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                }

                F8ActionButton(title: "Submit report") {
                    onReport(reason)
                }

            } else if isMine {

                F8ActionButton(
                    title: content == "post"
                    ? "Edit caption & visibility"
                    : "Edit comment",
                    primary: false,
                    action: onEdit
                )

                F8ActionButton(
                    title: "Delete \(content)",
                    primary: false
                ) {
                    stage = .delete
                }

            } else if canReport {

                if alreadyReported {

                    F8ActionButton(
                        title: "Cancel report",
                        primary: false
                    ) {
                        onReport(nil)
                    }

                } else {

                    F8ActionButton(
                        title: "Report \(content)",
                        primary: false
                    ) {
                        stage = .report
                    }
                }

            } else {

                Text("Sign in to report content.")
                    .foregroundStyle(Color.phInk2)
            }
        }
        .padding(20)
        .padding(.bottom, 18)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .background(
            Color.phSurface,
            in: UnevenRoundedRectangle(
                topLeadingRadius: 28,
                topTrailingRadius: 28
            )
        )
    }
}

// MARK: - Shared Action Button

private struct F8ActionButton: View {

    let title: String
    var primary = true
    let action: () -> Void

    var body: some View {

        Button(action: action) {

            Text(title)
                .font(.system(
                    size: 15,
                    weight: .semibold
                ))
                .foregroundStyle(
                    primary
                    ? Color.white
                    : Color.phInk
                )
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    primary
                    ? Color.phBrand
                    : Color.phSurface,
                    in: RoundedRectangle(
                        cornerRadius: 14
                    )
                )
                .overlay {

                    RoundedRectangle(cornerRadius: 14)
                        .strokeBorder(
                            primary
                            ? Color.clear
                            : Color.phInk,
                            lineWidth: 1
                        )
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Shared Page Header

private struct F8PageHeader: View {

    let title: String
    let close: () -> Void

    var body: some View {

        HStack(spacing: 12) {

            Button(action: close) {

                Image(systemName: "chevron.left")
                    .foregroundStyle(Color.phInk)
                    .frame(width: 44, height: 44)
                    .background(
                        Color.phSurface,
                        in: Circle()
                    )
                    .overlay {

                        Circle()
                            .strokeBorder(Color.phLine)
                    }
            }
            .buttonStyle(.plain)

            Text(title)
                .font(.system(
                    size: 22,
                    weight: .bold
                ))
                .foregroundStyle(Color.phInk)

            Spacer()
        }
    }
}

// MARK: - Edit Post

private struct F8EditPostView: View {

    @Environment(\.dismiss) private var dismiss

    let post: F8Post
    let onSave: (String, String) -> Void

    @State private var caption: String
    @State private var visibility: String

    init(
        post: F8Post,
        onSave: @escaping (String, String) -> Void
    ) {

        self.post = post
        self.onSave = onSave

        _caption = State(initialValue: post.caption)

        _visibility = State(initialValue: post.tag)
    }

    var body: some View {

        VStack(spacing: 12) {

            ScrollView {

                VStack(alignment: .leading, spacing: 14) {

                    F8PageHeader(title: "Edit post") {
                        dismiss()
                    }

                    F8PostImage(post: post)

                    Text("Caption")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    TextEditor(text: $caption)
                        .font(.system(size: 15))
                        .foregroundStyle(Color.phInk)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: 115)
                        .background(
                            Color.phSurface,
                            in: RoundedRectangle(
                                cornerRadius: 12
                            )
                        )
                        .overlay {

                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    caption.count > f8TextLimit
                                    ? Color.phBrand
                                    : Color.phLine
                                )
                        }

                    Text(
                        "\(caption.count) / \(f8TextLimit)"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(
                        caption.count > f8TextLimit
                        ? Color.phBrand
                        : Color.phInk2
                    )
                    .frame(
                        maxWidth: .infinity,
                        alignment: .trailing
                    )

                    if !post.isHighlight {

                        Text("WHO CAN SEE THIS")
                            .font(.system(
                                size: 12,
                                weight: .semibold
                            ))
                            .foregroundStyle(Color.phInk2)

                        VStack(spacing: 0) {

                            visibilityRow(
                                "Public",
                                label: "Everyone",
                                icon: "globe"
                            )

                            Divider()

                            visibilityRow(
                                "Friends only",
                                label: "Friends only",
                                icon: "person.2"
                            )

                        }
                        .background(
                            Color.phSurface,
                            in: RoundedRectangle(
                                cornerRadius: 14
                            )
                        )
                        .overlay {

                            RoundedRectangle(cornerRadius: 14)
                                .strokeBorder(Color.phLine)
                        }
                    }
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)

            F8ActionButton(title: "Save changes") {

                onSave(
                    caption.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ),
                    visibility
                )

                dismiss()
            }
            .disabled(caption.count > f8TextLimit)
            .opacity(
                caption.count > f8TextLimit
                ? 0.5
                : 1
            )
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .phScreenBackground()
    }

    private func visibilityRow(
        _ key: String,
        label: String,
        icon: String
    ) -> some View {

        Button {

            visibility = key

        } label: {

            HStack(spacing: 12) {

                Image(systemName: icon)
                    .foregroundStyle(Color.phInk)
                    .frame(width: 34, height: 34)
                    .background(
                        Color.phSand,
                        in: Circle()
                    )

                Text(label)
                    .font(.system(size: 15))
                    .foregroundStyle(Color.phInk)

                Spacer()

                Circle()
                    .strokeBorder(
                        visibility == key
                        ? Color.phBrand
                        : Color.phInk2,
                        lineWidth: visibility == key
                        ? 7
                        : 1
                    )
                    .frame(width: 24, height: 24)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Share Preview

private struct F8SharePreview: View {

    @Environment(\.dismiss) private var dismiss

    @State private var caption = ""
    @State private var visibility = "Public"
    @State private var showExternalShare = false
    @State private var showSystemShare = false
    @State private var showExporter = false
    @State private var showSaveError = false

    @FocusState private var captionFocused: Bool

    let onPublish: (String, String) -> Void

    private var shareText: String {

        let text = caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return [
            "Pottery for Beginners",
            "Completed 24 Oct · ★★★★☆",
            "PearlHunt",
            text
        ]
        .filter { !$0.isEmpty }
        .joined(separator: "\n")
    }

    var body: some View {

        ScrollView {

            VStack(alignment: .leading, spacing: 16) {

                F8PageHeader(title: "Share") {
                    dismiss()
                }

                previewCard

                Text("Add a caption")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)

                TextEditor(text: $caption)
                    .focused($captionFocused)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.phInk)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(
                        height: showExternalShare
                        ? 90
                        : 124
                    )
                    .background(
                        Color.phSurface,
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                    .overlay {

                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(
                                Color.phLine,
                                lineWidth: 1
                            )
                    }
                    .onChange(of: caption) { _, value in

                        if value.count > f8TextLimit {

                            caption = String(
                                value.prefix(f8TextLimit)
                            )
                        }
                    }

                Text(
                    "\(caption.count) / \(f8TextLimit)"
                )
                .font(.system(size: 12))
                .foregroundStyle(Color.phInk2)
                .frame(
                    maxWidth: .infinity,
                    alignment: .trailing
                )

                Text("VISIBLE TO")
                    .font(.system(
                        size: 12,
                        weight: .semibold
                    ))
                    .foregroundStyle(Color.phInk2)
                    .opacity(showExternalShare ? 0 : 1)

                HStack(spacing: 4) {

                    visibilityButton("Public")

                    visibilityButton("Friends only")
                }
                .padding(4)
                .background(
                    Color.phSand,
                    in: RoundedRectangle(
                        cornerRadius: 13
                    )
                )
                .opacity(showExternalShare ? 0 : 1)

                VStack(spacing: 10) {

                    F8ActionButton(
                        title: "Post to community feed"
                    ) {

                        onPublish(
                            caption.trimmingCharacters(
                                in: .whitespacesAndNewlines
                            ),
                            visibility
                        )

                        dismiss()
                    }

                    F8ActionButton(
                        title: "Share to other apps",
                        primary: false
                    ) {

                        captionFocused = false

                        showExternalShare = true
                    }
                }
                .padding(.top, 16)
                .opacity(showExternalShare ? 0 : 1)
            }
            .padding(20)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .phScreenBackground()
        .overlay {

            if showExternalShare {

                ZStack(alignment: .bottom) {

                    Color.black.opacity(0.01)
                        .ignoresSafeArea()
                        .onTapGesture {

                            showExternalShare = false
                        }

                    F8CustomSharePanel(
                        text: shareText,
                        onClose: {

                            showExternalShare = false
                        },
                        onMore: {
                            showExternalShare = false
                            showSystemShare = true
                        },
                        onSave: {
                            showExternalShare = false
                            showExporter = true
                        }
                    )
                    .frame(maxWidth: .infinity)
                    .shadow(
                        color: .black.opacity(0.15),
                        radius: 12
                    )
                    .transition(.move(edge: .bottom))
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .animation(
            .easeInOut(duration: 0.25),
            value: showExternalShare
        )
        .sheet(isPresented: $showSystemShare) {

            F8SystemShareSheet(
                text: shareText,
                onFinish: {
                    showSystemShare = false
                }
            )
            .presentationDetents([.large])
            .presentationBackground(Color.phSurface)
            .presentationDragIndicator(.visible)
        }
        .fileExporter(
            isPresented: $showExporter,
            document: F8ShareTextDocument(text: shareText),
            contentType: .plainText,
            defaultFilename: "PearlHunt"
        ) { result in

            switch result {

            case .success:
                showExternalShare = false

            case .failure:
                showSaveError = true
            }
        }
        .alert(
            "Unable to save file",
            isPresented: $showSaveError
        ) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: - Preview Card

    private var previewCard: some View {

        VStack(alignment: .leading, spacing: 0) {

            ZStack {

                LinearGradient(
                    colors: [
                        Color.phSand,
                        Color.phSand.opacity(0.65)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Circle()
                    .fill(Color.white.opacity(0.38))
                    .frame(width: 86, height: 86)

                Image("ReviewVase")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 38, height: 38)
                    .foregroundStyle(
                        Color(
                            red: 0.50,
                            green: 0.25,
                            blue: 0.13
                        )
                    )
            }
            .frame(height: 140)
            .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 5) {

                Text("Pottery for Beginners")
                    .font(.system(
                        size: 16,
                        weight: .bold
                    ))
                    .foregroundStyle(Color.phInk)

                Text("Completed 24 Oct · ★★★★☆")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)

                Text("PearlHunt")
                    .font(.system(
                        size: 12,
                        weight: .semibold
                    ))
                    .foregroundStyle(Color.phBrand)
            }
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
            .padding(12)
        }
        .background(
            Color.phSurface,
            in: RoundedRectangle(cornerRadius: 14)
        )
        .clipShape(
            RoundedRectangle(cornerRadius: 14)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(
                    Color.phLine,
                    lineWidth: 1
                )
        }
    }

    // MARK: - Visibility Button

    private func visibilityButton(
        _ title: String
    ) -> some View {

        Button {

            visibility = title

        } label: {

            Text(title)
                .font(.system(
                    size: 14,
                    weight: .semibold
                ))
                .foregroundStyle(
                    visibility == title
                    ? Color.phInk
                    : Color.phInk2
                )
                .frame(maxWidth: .infinity)
                .frame(height: 35)
                .background {

                    if visibility == title {

                        RoundedRectangle(cornerRadius: 9)
                            .fill(Color.phSurface)
                    }
                }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Comments View

private struct F8CommentsView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session

    let post: F8Post

    @Binding var comments: [F8Comment]

    @State private var commentText = ""
    @State private var optionsID: UUID?
    @State private var editingID: UUID?
    @State private var replyingTo: F8Comment?
    @State private var notice: String?

    @FocusState private var inputFocused: Bool

    private var userID: String? {
        session.currentUser?.id
    }

    private func isMine(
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

    private var canPost: Bool {

        userID != nil
        && !cleanText.isEmpty
        && commentText.count <= f8CommentLimit
    }

    private var visibleComments: [F8Comment] {

        comments.filter { comment in

            comment.reports.count < f8ReportLimit
            || isMine(comment)
            || (
                userID.map {
                    comment.reports[$0] != nil
                } ?? false
            )
        }
    }

    var body: some View {

        VStack(spacing: 0) {

            F8PageHeader(title: "Comments") {
                dismiss()
            }
            .padding(16)

            ScrollView {

                VStack(alignment: .leading, spacing: 16) {

                    postSummary

                    Divider()

                    if let notice {

                        Text(notice)
                            .font(.system(
                                size: 13,
                                weight: .medium
                            ))
                            .foregroundStyle(Color.green)
                    }

                    ForEach(visibleComments) { comment in

                        commentRow(comment)
                    }

                    if visibleComments.isEmpty {

                        Text("No comments yet")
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

            commentInput
        }
        .phScreenBackground()
        .overlay {

            if let id = optionsID,
               let comment = comments.first(
                   where: { $0.id == id }
               ) {

                F8ContentOptions(
                    content: "comment",
                    isMine: isMine(comment),
                    canReport: userID != nil,
                    alreadyReported: userID.map {
                        comment.reports[$0] != nil
                    } ?? false,
                    onClose: {
                        optionsID = nil
                    },
                    onEdit: {

                        optionsID = nil
                        editingID = comment.id
                        replyingTo = nil
                        commentText = comment.text
                        inputFocused = true
                    },
                    onDelete: {

                        deleteComment(id)
                    },
                    onReport: { reason in

                        reportComment(
                            id,
                            reason: reason
                        )
                    }
                )
            }
        }
    }

    // MARK: - Post Summary

    private var postSummary: some View {

        HStack(spacing: 12) {

            ZStack {

                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.phSand)

                if let data = post.photos.first,
                   let photo = UIImage(data: data) {

                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipped()

                } else {

                    Image(post.imageName)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 25, height: 25)
                        .foregroundStyle(.brown)
                }
            }
            .frame(width: 48, height: 48)
            .clipShape(
                RoundedRectangle(cornerRadius: 10)
            )

            VStack(alignment: .leading, spacing: 5) {

                Text(post.name)
                    .font(.system(
                        size: 15,
                        weight: .bold
                    ))
                    .foregroundStyle(Color.phInk)

                Text(post.caption)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.phInk2)
            }

            Spacer()
        }
    }

    // MARK: - Comment Row

    private func commentRow(
        _ comment: F8Comment
    ) -> some View {

        HStack(alignment: .top, spacing: 12) {

            Text(
                comment.authorName
                    .split(separator: " ")
                    .prefix(2)
                    .map {
                        String($0.prefix(1))
                    }
                    .joined()
                    .uppercased()
            )
            .font(.system(
                size: 12,
                weight: .bold
            ))
            .foregroundStyle(Color.phBrand)
            .frame(width: 38, height: 38)
            .background(
                Color.phBrand.opacity(0.10),
                in: Circle()
            )

            VStack(alignment: .leading, spacing: 5) {

                Text(comment.authorName)
                    .font(.system(
                        size: 15,
                        weight: .bold
                    ))
                    .foregroundStyle(Color.phInk)

                if comment.reports.count >= f8ReportLimit {

                    Text("Hidden while under review")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    if let userID,
                       comment.reports[userID] != nil {

                        Button("Cancel report") {

                            reportComment(
                                comment.id,
                                reason: nil
                            )
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(Color.phBrand)
                    }

                } else {

                    if let name = comment.replyToName {

                        Text("Reply to \(name)")
                            .font(.system(
                                size: 12,
                                weight: .medium
                            ))
                            .foregroundStyle(Color.phBrand)
                    }

                    Text(comment.text)
                        .font(.system(size: 14))
                        .foregroundStyle(Color.phInk)

                    HStack(spacing: 5) {

                        Text(
                            comment.createdAt,
                            style: .relative
                        )

                        if comment.edited {
                            Text("· Edited")
                        }

                        Text("·")

                        Button("Reply") {

                            replyingTo = comment
                            editingID = nil
                            commentText = ""
                            inputFocused = true
                        }
                        .buttonStyle(.plain)
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phInk2)
                }
            }

            Spacer(minLength: 4)

            if comment.reports.count < f8ReportLimit {

                Button {

                    inputFocused = false
                    optionsID = comment.id

                } label: {

                    Image(systemName: "ellipsis")
                        .foregroundStyle(Color.phInk)
                        .frame(width: 34, height: 34)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Comment Input

    private var commentInput: some View {

        VStack(alignment: .trailing, spacing: 8) {

            if editingID != nil || replyingTo != nil {

                HStack {

                    Text(
                        editingID != nil
                        ? "Editing comment"
                        : "Replying to \(replyingTo?.authorName ?? "")"
                    )
                    .font(.system(
                        size: 13,
                        weight: .medium
                    ))
                    .foregroundStyle(Color.phInk2)

                    Spacer()

                    Button {

                        resetComposer()

                    } label: {

                        Image(systemName: "xmark.circle")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Color.phInk2)
                }
            }

            if commentText.count > f8CommentLimit {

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
                    text: $commentText,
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
                            commentText.count > f8CommentLimit
                            ? Color.phBrand
                            : Color.phLine
                        )
                }

                Button(action: publishComment) {

                    Text(
                        editingID != nil
                        ? "Save"
                        : "Post"
                    )
                    .font(.system(
                        size: 14,
                        weight: .semibold
                    ))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .background(
                        Color.phBrand,
                        in: RoundedRectangle(
                            cornerRadius: 10
                        )
                    )
                }
                .buttonStyle(.plain)
                .disabled(!canPost)
                .opacity(canPost ? 1 : 0.5)
            }

            Text(
                "\(commentText.count) / \(f8CommentLimit)"
            )
            .font(.system(size: 12))
            .foregroundStyle(
                commentText.count > f8CommentLimit
                ? Color.phBrand
                : Color.phInk2
            )
        }
        .padding(20)
        .background(Color.phSurface)
    }

    // MARK: - Reset Composer

    private func resetComposer() {

        editingID = nil
        replyingTo = nil
        commentText = ""
        inputFocused = false
    }

    // MARK: - Publish Comment

    private func publishComment() {

        guard canPost,
              let user = session.currentUser,
              let uid = user.id else {
            return
        }

        if let id = editingID {

            guard let index = comments.firstIndex(
                where: { $0.id == id }
            ),
            isMine(comments[index]) else {
                return
            }

            if comments[index].text != cleanText {

                comments[index].text = cleanText
                comments[index].edited = true
            }

        } else {

            comments.append(

                F8Comment(
                    authorName: user.fullName,
                    text: cleanText,
                    authorID: uid,
                    replyToName: replyingTo?.authorName
                )
            )
        }

        resetComposer()
    }

    // MARK: - Delete Comment

    private func deleteComment(_ id: UUID) {

        guard let comment = comments.first(
            where: { $0.id == id }
        ),
        isMine(comment) else {
            return
        }

        comments.removeAll {
            $0.id == id
        }

        optionsID = nil

        if editingID == id || replyingTo?.id == id {

            resetComposer()
        }

        notice = "Comment deleted."
    }

    // MARK: - Report Comment

    private func reportComment(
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

// MARK: - Community Host Highlight

private struct F8HighlightView: View {

    @Environment(\.dismiss) private var dismiss

    let onPublish: (String, String, [Data]) -> Void

    @State private var event = ""
    @State private var caption = ""
    @State private var selections: [PhotosPickerItem] = []
    @State private var photos: [Data] = []
    @State private var loading = false
    @State private var photoError = false

    private var valid: Bool {

        !event.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty

        && !caption.trimmingCharacters(
            in: .whitespacesAndNewlines
        ).isEmpty

        && caption.count <= f8HighlightLimit

        && !photos.isEmpty

        && !loading
    }

    var body: some View {

        VStack(spacing: 12) {

            ScrollView {

                VStack(alignment: .leading, spacing: 16) {

                    HStack {

                        F8PageHeader(
                            title: "New highlight"
                        ) {
                            dismiss()
                        }

                        Text("Host")
                            .font(.system(
                                size: 12,
                                weight: .semibold
                            ))
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(
                                Color.phInk,
                                in: RoundedRectangle(
                                    cornerRadius: 7
                                )
                            )
                    }

                    Text("Event")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    TextField(
                        "Event name",
                        text: $event
                    )
                    .padding(12)
                    .background(
                        Color.phSurface,
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                    .overlay {

                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.phLine)
                    }

                    Text("PHOTOS")
                        .font(.system(
                            size: 12,
                            weight: .semibold
                        ))
                        .foregroundStyle(Color.phInk2)

                    ScrollView(.horizontal) {

                        HStack(spacing: 10) {

                            ForEach(
                                photos.indices,
                                id: \.self
                            ) { index in

                                if let image = UIImage(
                                    data: photos[index]
                                ) {

                                    Image(uiImage: image)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(
                                            width: 100,
                                            height: 100
                                        )
                                        .clipped()
                                        .clipShape(
                                            RoundedRectangle(
                                                cornerRadius: 12
                                            )
                                        )
                                }
                            }

                            PhotosPicker(
                                selection: $selections,
                                maxSelectionCount: 3,
                                matching: .images
                            ) {

                                VStack(spacing: 6) {

                                    Image(systemName: "plus")
                                        .font(.system(size: 22))

                                    Text("Add photos")
                                        .font(.system(size: 12))
                                }
                                .foregroundStyle(Color.phInk2)
                                .frame(
                                    width: 100,
                                    height: 100
                                )
                                .background(
                                    Color.phSand,
                                    in: RoundedRectangle(
                                        cornerRadius: 12
                                    )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .scrollIndicators(.hidden)

                    if loading {

                        ProgressView()
                    }

                    if photoError {

                        Text(
                            "Some photos could not be loaded."
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(Color.phBrand)
                    }

                    Text("Caption")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    TextEditor(text: $caption)
                        .font(.system(size: 15))
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .frame(height: 140)
                        .background(
                            Color.phSurface,
                            in: RoundedRectangle(
                                cornerRadius: 12
                            )
                        )
                        .overlay {

                            RoundedRectangle(cornerRadius: 12)
                                .strokeBorder(
                                    caption.count > f8HighlightLimit
                                    ? Color.phBrand
                                    : Color.phLine
                                )
                        }

                    Text(
                        "\(caption.count) / \(f8HighlightLimit)"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(
                        caption.count > f8HighlightLimit
                        ? Color.phBrand
                        : Color.phInk2
                    )
                    .frame(
                        maxWidth: .infinity,
                        alignment: .trailing
                    )

                    Label(
                        "Highlights appear in Community feed with an Event highlight tag.",
                        systemImage: "info.circle"
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)
                    .padding(12)
                    .background(
                        Color.phSand,
                        in: RoundedRectangle(
                            cornerRadius: 12
                        )
                    )
                }
                .padding(20)
            }
            .scrollIndicators(.hidden)

            F8ActionButton(
                title: "Publish highlight"
            ) {

                guard valid else {
                    return
                }

                onPublish(
                    event.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ),
                    caption.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ),
                    photos
                )

                dismiss()
            }
            .disabled(!valid)
            .opacity(valid ? 1 : 0.5)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .phScreenBackground()
        .onChange(of: selections) { _, items in

            loading = true
            photoError = false

            Task { @MainActor in

                var loaded: [Data] = []

                for item in items {

                    if let raw = try? await item.loadTransferable(
                        type: Data.self
                    ),
                    let image = UIImage(data: raw),
                    let data = image.jpegData(
                        compressionQuality: 0.65
                    ) {

                        loaded.append(data)
                    }
                }

                guard selections == items else {
                    return
                }

                photos = loaded

                photoError = loaded.count != items.count

                loading = false
            }
        }
    }
}

// MARK: - System Share Sheet

private struct F8SystemShareSheet:
    UIViewControllerRepresentable {

    let text: String
    let onFinish: () -> Void

    func makeUIViewController(
        context: Context
    ) -> UIActivityViewController {

        let controller = UIActivityViewController(
            activityItems: [text],
            applicationActivities: nil
        )

        controller.excludedActivityTypes = [
            .copyToPasteboard
        ]

        controller.completionWithItemsHandler = {
            _, _, _, _ in

            onFinish()
        }

        return controller
    }

    func updateUIViewController(
        _ uiViewController: UIActivityViewController,
        context: Context
    ) {
    }
}

// MARK: - Custom Share Panel

private struct F8CustomSharePanel: View {

    let text: String
    let onClose: () -> Void
    let onMore: () -> Void
    let onSave: () -> Void

    var body: some View {

        VStack(spacing: 14) {

            Capsule()
                .fill(Color.phLine)
                .frame(width: 36, height: 4)

            HStack(spacing: 12) {

                ZStack {

                    LinearGradient(
                        colors: [
                            Color(
                                red: 0.95,
                                green: 0.85,
                                blue: 0.78
                            ),
                            Color(
                                red: 0.89,
                                green: 0.66,
                                blue: 0.53
                            )
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    Circle()
                        .fill(.white.opacity(0.45))
                        .frame(width: 30, height: 30)

                    Image("ReviewVase")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                        .foregroundStyle(.brown)
                }
                .frame(width: 44, height: 44)
                .clipShape(
                    RoundedRectangle(cornerRadius: 12)
                )

                VStack(alignment: .leading, spacing: 4) {

                    Text("Pottery for Beginners")
                        .font(.system(
                            size: 15,
                            weight: .semibold
                        ))
                        .foregroundStyle(Color.phInk)

                    Text("PearlHunt")
                        .font(.system(size: 12))
                        .foregroundStyle(Color.phInk2)
                }

                Spacer()

                Button(action: onClose) {

                    Image(systemName: "xmark")
                        .font(.system(
                            size: 14,
                            weight: .semibold
                        ))
                        .foregroundStyle(Color.phInk)
                        .frame(width: 34, height: 34)
                        .background(
                            Color.phSand,
                            in: Circle()
                        )
                }
                .buttonStyle(.plain)
            }

            Divider()

            HStack(spacing: 0) {

                shareCircle(
                    "Share",
                    icon: "square.and.arrow.up",
                    primary: true,
                    action: onMore
                )

                shareCircle(
                    "Copy",
                    icon: "doc.on.doc"
                ) {

                    UIPasteboard.general.string = text

                    onClose()
                }

                shareCircle(
                    "Save",
                    icon: "arrow.down.to.line"
                ) {
                    onSave()
                }
            }
            .padding(.vertical, 8)
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 30)
        .background(Color.phSurface)
        .clipShape(
            UnevenRoundedRectangle(
                topLeadingRadius: 26,
                topTrailingRadius: 26
            )
        )
    }

    // MARK: - Circular Share Button

    private func shareCircle(
        _ title: String,
        icon: String,
        primary: Bool = false,
        action: @escaping () -> Void
    ) -> some View {

        Button(action: action) {

            VStack(spacing: 8) {

                Image(systemName: icon)
                    .font(.system(size: 24))
                    .foregroundStyle(
                        primary
                        ? Color.white
                        : Color.phInk
                    )
                    .frame(width: 60, height: 60)
                    .background(
                        primary
                        ? Color.phBrand
                        : Color.phSand,
                        in: Circle()
                    )

                Text(title)
                    .font(.system(
                        size: 13,
                        weight: .medium
                    ))
                    .foregroundStyle(Color.phInk)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Share Text Document

private struct F8ShareTextDocument: FileDocument {

    static var readableContentTypes: [UTType] {
        [.plainText]
    }

    var text: String

    init(text: String) {

        self.text = text
    }

    init(configuration: ReadConfiguration) throws {

        let data = configuration.file
            .regularFileContents ?? Data()

        text = String(
            decoding: data,
            as: UTF8.self
        )
    }

    func fileWrapper(
        configuration: WriteConfiguration
    ) throws -> FileWrapper {

        FileWrapper(
            regularFileWithContents: Data(text.utf8)
        )
    }
}

// MARK: - Preview

#Preview {

    SocialHomeView()
        .environment(SessionStore())
}
