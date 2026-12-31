import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Edit Post

struct F8EditPostView: View {

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session

    let post: F8Post
    let onSave: (F8Post) -> Void

    @State private var model: F8EditPostViewModel
    @State private var now = Date()

    init(post: F8Post, onSave: @escaping (F8Post) -> Void) {
        self.post = post
        self.onSave = onSave
        _model = State(initialValue: F8EditPostViewModel(post: post))
    }

    var body: some View {

        VStack(spacing: 12) {

            ScrollView {

                VStack(alignment: .leading, spacing: 14) {

                    F8PageHeader(title: model.canEditContent(at: now) || post.isHighlight ? "Edit post" : "Edit visibility") {
                        if !model.saving {
                            dismiss()
                        }
                    }

                    if model.canEditContent(at: now) {

                        editablePhotos

                    } else {

                        F8PostMediaGallery(post: post, detail: true)
                    }

                    if model.canEditContent(at: now) {
                        Text("Caption")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.phInk2)

                        TextEditor(text: $model.caption)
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
                                        model.caption.count > model.captionLimit
                                        ? Color.phBrand
                                        : Color.phLine
                                    )
                            }

                        Text(
                            "\(model.caption.count) / \(model.captionLimit)"
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(
                            model.caption.count > model.captionLimit
                            ? Color.phBrand
                            : Color.phInk2
                        )
                        .frame(
                            maxWidth: .infinity,
                            alignment: .trailing
                        )
                    } else if !post.caption.isEmpty {

                        Text(post.caption)
                            .font(.phBody)
                            .foregroundStyle(Color.phInk)
                    }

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
            .disabled(model.saving)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                let allowed = F8CommentThreadLogic.canEdit(post.createdAt, now: context.date)

                VStack(spacing: 6) {
                    if !allowed {
                        Text(post.isHighlight
                             ? "The five-minute editing period has ended."
                             : "Caption and photos are locked. You can still change visibility.")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk2)
                    }
                    F8ActionButton(
                        title: model.saving ? "Saving..." : "Save changes"
                    ) {

                        model.save(session: session) { updated in
                            onSave(updated)
                            dismiss()
                        }
                    }
                    .disabled(!model.canSave(at: context.date))
                    .opacity(
                        model.canSave(at: context.date) ? 1 : 0.5
                    )
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)
                }
            }
        }
        .phScreenBackground()
        .interactiveDismissDisabled(model.saving)
        .task {
            while !Task.isCancelled {
                now = Date()

                do {
                    try await Task.sleep(for: .seconds(1))
                } catch {
                    return
                }
            }
        }
        .alert(
            "Could not save changes",
            isPresented: Binding(
                get: { model.saveError != nil },
                set: { if !$0 { model.saveError = nil } }
            )
        ) {

            Button("OK", role: .cancel) {
                model.saveError = nil
            }

        } message: {

            Text(model.saveError ?? "")
        }
        .onChange(of: model.photoSelections) { _, items in

            model.loadPhotos(items)
        }
    }

    private var editablePhotos: some View {

        VStack(alignment: .leading, spacing: 10) {

            Text("PHOTOS")
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)

            ScrollView(.horizontal) {

                HStack(spacing: 10) {

                    ForEach(model.existingURLs.indices, id: \.self) { index in

                        AsyncImage(
                            url: URL(string: model.existingURLs[index])
                        ) { image in

                            image.resizable().scaledToFill()

                        } placeholder: {

                            ProgressView()
                        }
                        .frame(width: 100, height: 100)
                        .background(Color.phSand)
                        .clipped()
                        .clipShape(
                            RoundedRectangle(cornerRadius: 12)
                        )
                        .overlay(alignment: .topTrailing) {

                            photoRemoveButton {
                                model.existingURLs.remove(at: index)
                            }
                        }
                    }

                    ForEach(model.newPhotos.indices, id: \.self) { index in

                        if let image = UIImage(
                            data: model.newPhotos[index]
                        ) {

                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 100, height: 100)
                                .clipped()
                                .clipShape(
                                    RoundedRectangle(cornerRadius: 12)
                                )
                                .overlay(alignment: .topTrailing) {

                                    photoRemoveButton {
                                        model.newPhotos.remove(at: index)
                                    }
                                }
                        }
                    }

                    if model.photoCount < 3 {

                        PhotosPicker(
                            selection: $model.photoSelections,
                            maxSelectionCount: 3 - model.photoCount,
                            matching: .images
                        ) {

                            VStack(spacing: 6) {

                                Image(systemName: "plus")
                                    .font(.system(size: 22))

                                Text("Add photos")
                                    .font(.phCaption)
                            }
                            .foregroundStyle(Color.phInk2)
                            .frame(width: 100, height: 100)
                            .background(
                                Color.phSand,
                                in: RoundedRectangle(
                                    cornerRadius: 12
                                )
                            )
                        }
                        .disabled(model.loadingPhotos)
                    }
                }
            }
            .scrollIndicators(.hidden)

            if model.loadingPhotos {
                ProgressView()
            }

            Text("\(model.photoCount) / 3 photos")
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
    }

    private func photoRemoveButton(
        action: @escaping () -> Void
    ) -> some View {

        Button(action: action) {

            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(Color.white, Color.phInk)
                .padding(5)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Remove photo")
        .disabled(model.loadingPhotos || model.saving)
    }

    private func visibilityRow(
        _ key: String,
        label: String,
        icon: String
    ) -> some View {

        Button {

            model.visibility = key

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
                        model.visibility == key
                        ? Color.phBrand
                        : Color.phInk2,
                        lineWidth: model.visibility == key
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
