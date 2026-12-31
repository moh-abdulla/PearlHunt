import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

// MARK: - Community Post Card

struct F8PostCard: View {

    let post: F8Post
    let liked: Bool
    let onLike: () -> Void
    let onComment: () -> Void
    let onOptions: () -> Void
    var likeBusy = false
    var onProfile: () -> Void = {}

    private var commentCount: Int {

        post.commentEntries.filter {
            !$0.isDeleted && $0.reportCount < f8ReportLimit
        }.count
    }

    var body: some View {

        VStack(alignment: .leading, spacing: 12) {

            HStack(spacing: 10) {

                Button(action: onProfile) {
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

                            TimelineView(.periodic(from: .now, by: 60)) { context in
                                Text(F8CommentThreadLogic.postTimestamp(post.createdAt, now: context.date)
                                     + (post.edited ? " · Edited" : ""))
                                    .font(.system(size: 12))
                                    .foregroundStyle(Color.phInk2)
                            }
                        }

                        Spacer(minLength: 4)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(post.authorID == nil)
                .accessibilityLabel("View profile of " + post.name)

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
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Post options")
            }
            .zIndex(1)

            F8PostMediaGallery(post: post, detail: false, onPlaceholderTap: onComment)

            if let title = post.activityTitle {
                Text(title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onComment)
            }

            if !post.caption.isEmpty {

                Text(post.caption)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.phInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onComment)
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
                .contentShape(Rectangle())
                .onTapGesture(perform: onComment)
            }

            HStack(spacing: 20) {

                F8PostLikeButton(count: post.likes + post.likedBy.count,
                                 liked: liked, busy: likeBusy, action: onLike)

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
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background {
            RoundedRectangle(cornerRadius: 18)
                .fill(Color.phSurface)
                .contentShape(Rectangle())
                .onTapGesture(perform: onComment)
        }
        .overlay {

            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(
                    Color.phLine,
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
        .shadow(
            color: .black.opacity(0.06),
            radius: 5,
            y: 3
        )
    }
}

struct F8PostLikeButton: View {
    let count: Int
    let liked: Bool
    let busy: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("\(count)", systemImage: liked ? "heart.fill" : "heart")
                .font(.system(size: 13))
                .foregroundStyle(liked ? Color.phBrand : Color.phInk)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(busy)
        .accessibilityLabel(liked ? "Unlike post" : "Like post")
        .accessibilityValue("\(count) likes")
    }
}

// MARK: - Post Image

struct F8PostImage: View {

    let post: F8Post

    var body: some View {

        if let category = post.activityCategory {
            F8ActivityImage(category: category, photoURL: post.activityPhotoURL, height: 150)
        } else if let urls = post.highlightPhotoURLs,
                  !urls.isEmpty {

            ScrollView(.horizontal) {

                HStack(spacing: 8) {

                    ForEach(urls.indices, id: \.self) { index in

                        AsyncImage(
                            url: URL(string: urls[index])
                        ) { phase in

                            if let image = phase.image {

                                image
                                    .resizable()
                                    .scaledToFill()

                            } else if phase.error != nil {

                                ZStack {
                                    Color.phSand
                                    Image(systemName: "photo")
                                        .foregroundStyle(Color.phInk2)
                                }

                            } else {

                                ZStack {
                                    Color.phSand
                                    ProgressView()
                                }
                            }
                        }
                        .frame(width: 260, height: 150)
                        .clipped()
                        .clipShape(
                            RoundedRectangle(cornerRadius: 14)
                        )
                    }
                }
            }
            .scrollIndicators(.hidden)
            .frame(height: 150)

        } else if !post.photos.isEmpty {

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


private enum F8GallerySource {
    case remote(URL)
    case local(Data)
}

private struct F8GallerySelection: Identifiable {
    let index: Int
    var id: Int { index }
}

struct F8PostMediaGallery: View {
    let post: F8Post
    let detail: Bool
    var onPlaceholderTap: (() -> Void)? = nil
    @State private var selection: F8GallerySelection?

    private var previewHeight: CGFloat { detail ? 200 : 150 }

    private var photos: [F8GallerySource] {
        let remote = (post.highlightPhotoURLs ?? []).compactMap { URL(string: $0) }.map { F8GallerySource.remote($0) }
        if !remote.isEmpty { return remote }

        if let value = post.activityPhotoURL, let url = URL(string: value), !value.isEmpty {
            return [.remote(url)]
        }
        return post.photos.map { .local($0) }
    }

    var body: some View {
        Group {
            if photos.isEmpty {
                F8PostImage(post: post)
                    .contentShape(Rectangle())
                    .onTapGesture { onPlaceholderTap?() }
            } else {
                GeometryReader { proxy in
                    if photos.count == 1 {
                        preview(photos[0], index: 0, width: proxy.size.width)
                    } else {
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                ForEach(photos.indices, id: \.self) { i in
                                    preview(photos[i], index: i, width: proxy.size.width * 0.79)
                                }
                            }
                            .scrollTargetLayout()
                        }
                        .scrollTargetBehavior(.viewAligned)
                        .scrollIndicators(.hidden)
                    }
                }
                .frame(height: previewHeight)
            }
        }
        .fullScreenCover(item: $selection) { item in
            F8FullscreenPhotos(photos: photos, initialIndex: item.index)
        }
    }

    private func preview(_ photo: F8GallerySource, index: Int, width: CGFloat) -> some View {
        Button {
            selection = F8GallerySelection(index: index)
        } label: {
            F8GalleryPhoto(photo: photo, fill: true)
                .frame(width: width, height: previewHeight)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open photo \(index + 1)")
    }
}

private struct F8GalleryPhoto: View {
    let photo: F8GallerySource
    let fill: Bool

    var body: some View {
        switch photo {
        case .remote(let url):
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().aspectRatio(contentMode: fill ? .fill : .fit)
                } else if phase.error != nil {
                    Image(systemName: "photo").foregroundStyle(.secondary)
                } else {
                    ProgressView()
                }
            }
        case .local(let data):
            if let image = UIImage(data: data) {
                Image(uiImage: image).resizable().aspectRatio(contentMode: fill ? .fill : .fit)
            } else {
                Image(systemName: "photo").foregroundStyle(.secondary)
            }
        }
    }
}

private struct F8FullscreenPhotos: View {
    @Environment(\.dismiss) private var dismiss
    let photos: [F8GallerySource]
    @State private var index: Int

    init(photos: [F8GallerySource], initialIndex: Int) {
        self.photos = photos
        _index = State(initialValue: initialIndex)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            TabView(selection: $index) {
                ForEach(photos.indices, id: \.self) { i in
                    F8GalleryPhoto(photo: photos[i], fill: false)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .clipped()
                        .tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .overlay(alignment: .top) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 19, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .background(.white.opacity(0.14), in: Circle())
                }
                .accessibilityLabel("Close photos")
                Spacer()
                if photos.count > 1 {
                    Text("\(index + 1) / \(photos.count)")
                        .font(.subheadline.weight(.semibold))
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        .environment(\.colorScheme, .dark)
    }
}
