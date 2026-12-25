import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Comments View

struct F8CommentsView: View {
    @Environment(SessionStore.self) private var session
    let post: F8Post
    @Binding var comments: [F8Comment]

    var body: some View {
        F8CommentsContent(session: session, post: post, comments: $comments)
    }
}

private struct F8CommentsContent: View {
    @Environment(\.dismiss) private var dismiss
    let post: F8Post
    @State private var model: F8CommentsViewModel
    @FocusState private var inputFocused: Bool

    init(session: SessionStore, post: F8Post, comments: Binding<[F8Comment]>) {
        self.post = post
        _model = State(initialValue: F8CommentsViewModel(
            session: session, post: post, comments: comments
        ))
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

                    if let notice = model.notice {

                        Text(notice)
                            .font(.system(
                                size: 13,
                                weight: .medium
                            ))
                            .foregroundStyle(Color.green)
                    }

                    ForEach(model.visibleComments) { comment in

                        commentRow(comment)
                    }

                    if model.visibleComments.isEmpty {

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
                .disabled(model.savingComment)
        }
        .phScreenBackground()
        .onChange(of: model.composerResetID) { _, _ in
            inputFocused = false
        }
        .alert("Comments", isPresented: Binding(
            get: { model.commentError != nil },
            set: { if !$0 { model.commentError = nil } }
        )) {
            Button("OK", role: .cancel) {
                model.commentError = nil
            }
        } message: {
            Text(model.commentError ?? "")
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

                if let urlString = post.highlightPhotoURLs?.first,
                   let url = URL(string: urlString) {

                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        Image(systemName: "photo")
                            .foregroundStyle(Color.phInk2)
                    }
                    .frame(width: 48, height: 48)
                    .clipped()

                } else if let data = post.photos.first,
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

                if comment.reportCount >= f8ReportLimit {

                    Text("Hidden while under review")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    if let userID = model.userID,
                       comment.reports[userID] != nil {

                        Button("Cancel report") {

                            model.reportComment(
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

                            model.replyingTo = comment
                            model.editingID = nil
                            model.commentText = ""
                            inputFocused = true
                        }
                        .buttonStyle(.plain)
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phInk2)
                }
            }

            Spacer(minLength: 4)

            if comment.reportCount < f8ReportLimit {

                Button {

                    inputFocused = false
                    model.optionsID = comment.id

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
                    .frame(height: 40)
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
