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

    private var commentCount: Int {

        post.commentEntries.filter {
            !$0.isDeleted && $0.reportCount < f8ReportLimit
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
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Post options")
            }

            F8PostImage(post: post)

            if let title = post.activityTitle {
                Text(title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
            }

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
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(liked ? "Unlike" : "Like")
                .accessibilityValue("\(post.likes + post.likedBy.count) likes")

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
