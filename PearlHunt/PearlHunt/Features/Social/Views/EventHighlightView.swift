import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI

// MARK: - Community Host Highlight

struct F8HighlightView: View {

    @Environment(\.dismiss) private var dismiss

    let onPublish: @MainActor @Sendable (String, String, [Data]) async throws -> Void

    @State private var model = F8HighlightViewModel()

    var body: some View {

        VStack(spacing: 12) {

            ScrollView {

                VStack(alignment: .leading, spacing: 16) {

                    HStack {

                        F8PageHeader(
                            title: "New highlight"
                        ) {
                            if !model.publishing {
                                dismiss()
                            }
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
                        text: $model.event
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
                                model.photos.indices,
                                id: \.self
                            ) { index in

                                if let image = UIImage(
                                    data: model.photos[index]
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
                                selection: $model.selections,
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

                    if !model.photos.isEmpty {

                        Button("Remove all photos") {

                            model.selections = []
                            model.photos = []
                            model.photoError = false
                        }
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                    }

                    if model.loading {

                        ProgressView()
                    }

                    if model.photoError {

                        Text(
                            "Some photos could not be loaded."
                        )
                        .font(.system(size: 12))
                        .foregroundStyle(Color.phBrand)
                    }

                    Text("Caption")
                        .font(.system(size: 13))
                        .foregroundStyle(Color.phInk2)

                    TextEditor(text: $model.caption)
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
                                    model.caption.count > f8HighlightLimit
                                    ? Color.phBrand
                                    : Color.phLine
                                )
                        }

                    Text(
                        "\(model.caption.count) / \(f8HighlightLimit)"
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(
                        model.caption.count > f8HighlightLimit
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
            .disabled(model.publishing)

            F8ActionButton(
                title: model.publishing ? "Publishing..." : "Publish highlight"
            ) {

                model.publish(onPublish: { [onPublish] event, caption, photos in
                    try await onPublish(event, caption, photos)
                }) {
                    dismiss()
                }
            }
            .disabled(!model.valid)
            .opacity(model.valid ? 1 : 0.5)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
        }
        .phScreenBackground()
        .interactiveDismissDisabled(model.publishing)
        .alert(
            "Could not publish",
            isPresented: Binding(
                get: { model.publishError != nil },
                set: { if !$0 { model.publishError = nil } }
            )
        ) {

            Button("OK", role: .cancel) {
                model.publishError = nil
            }

        } message: {

            Text(model.publishError ?? "")
        }
        .onChange(of: model.selections) { _, items in

            model.loadPhotos(items)
        }
    }
}
