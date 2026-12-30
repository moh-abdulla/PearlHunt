import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Community Home

struct SocialHomeView: View {
    @Environment(SessionStore.self) private var session

    var body: some View {
        F8CommunityContent(session: session)
    }
}

private struct F8CommunityContent: View {
    let session: SessionStore
    @State private var model: F8CommunityViewModel

    private struct FeedLoadKey: Hashable {
        let uid: String?
        let blocked: Set<String>
        let tab: Int
    }

    init(session: SessionStore) {
        self.session = session
        _model = State(initialValue: F8CommunityViewModel(session: session))
    }

    var body: some View {

        VStack(spacing: 16) {

            header

            tabSelector
                .padding(.horizontal, 20)

            if model.selectedTab == 0 {

                ScrollView {

                    VStack(spacing: 14) {

                        if let notice = model.notice {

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

                        ForEach(model.visiblePosts) { post in
                            postRow(post)
                        }

                        if model.visiblePosts.isEmpty {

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
            model.optionsPostID == nil ? .visible : .hidden,
            for: .tabBar
        )
        .toolbarBackground(Color.phSurface, for: .tabBar)
        .toolbarBackground(.visible, for: .tabBar)
        .task(id: FeedLoadKey(uid: model.userID,
                              blocked: BlockList.shared.blockedIds,
                              tab: model.selectedTab)) {
            if model.selectedTab == 0 { await model.loadMyPosts() }
        }
        .alert("Community Feed", isPresented: Binding(
            get: { model.databaseError != nil },
            set: { if !$0 { model.databaseError = nil } }
        )) {
            Button("OK", role: .cancel) { model.databaseError = nil }
        } message: {
            Text(model.databaseError ?? "")
        }
        .overlay {

            if let id = model.optionsPostID,
               let post = model.posts.first(
                   where: { $0.id == id }
               ) {

                F8ContentOptions(
                    content: "post",
                    isMine: model.isMine(post),
                    canReport: model.userID != nil,
                    alreadyReported: model.userID.map {
                        post.reports[$0] != nil
                    } ?? false,
                    onClose: {
                        model.optionsPostID = nil
                    },
                    onEdit: {
                        model.optionsPostID = nil
                        model.editingPost = post
                    },
                    onDelete: {
                        model.deletePost(id)
                    },
                    onReport: { reason in
                        model.reportPost(id, reason: reason)
                    }
                )
            }
        }
        .fullScreenCover(
            isPresented: $model.showSharePreview
        ) {

            F8EntryPicker { entry, caption, visibility in

                model.publish(
                    caption: caption,
                    visibility: visibility,
                    entry: entry
                )
            }
            .phAdaptiveWidth()
        }
        .fullScreenCover(
            isPresented: $model.showHighlight
        ) {

            F8HighlightView { event, caption, photos in

                try await model.publishHighlight(
                    event: event,
                    caption: caption,
                    photos: photos
                )
            }
            .phAdaptiveWidth()
        }
        .fullScreenCover(
            item: $model.editingPost
        ) { post in

            F8EditPostView(post: post) { updated in

                model.applyEditedPost(updated)
            }
            .phAdaptiveWidth()
        }
        .fullScreenCover(
            item: $model.selectedCommentPost
        ) { post in

            F8CommentsView(
                post: post,
                comments: Binding(
                    get: {
                        model.comments(for: post.id)
                    },
                    set: { updated in
                        model.setComments(updated, for: post.id)
                    }
                ),
                onBlocked: { uid in model.applyCommentBlock(uid) }
            )
            .phAdaptiveWidth()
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
                    model.showHighlight = true
                } else {
                    model.showSharePreview = true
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

            model.selectedTab = index

        } label: {

            Text(title)
                .font(.system(
                    size: 14,
                    weight: .semibold
                ))
                .foregroundStyle(
                    model.selectedTab == index
                    ? Color.phInk
                    : Color.phInk2
                )
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                // The whole segment is tappable, not just the word.
                .contentShape(Rectangle())
                .background {

                    if model.selectedTab == index {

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

        if post.reportCount >= f8ReportLimit {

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

                if model.isMine(post) {

                    Button("Post options") {
                        model.optionsPostID = post.id
                    }
                    .foregroundStyle(Color.phBrand)
                }

                if let userID = model.userID,
                   post.reports[userID] != nil {

                    Button("Cancel report") {
                        model.reportPost(post.id, reason: nil)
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
                liked: model.userID.map {
                    post.likedBy.contains($0)
                } ?? false,
                onLike: {
                    model.toggleLike(post.id)
                },
                onComment: {
                    model.selectedCommentPost = post
                },
                onOptions: {
                    model.optionsPostID = post.id
                }
            )
        }
    }

}

// MARK: - Preview

#Preview {

    SocialHomeView()
        .environment(SessionStore())
}

