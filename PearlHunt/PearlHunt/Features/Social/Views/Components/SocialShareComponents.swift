import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

// MARK: - System Share Sheet

struct F8SystemShareSheet:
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

struct F8CustomSharePanel: View {

    let entry: HobbyEntry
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

                CategoryThumbnail(category: entry.category, size: 44)

                VStack(alignment: .leading, spacing: 4) {

                    Text(entry.title)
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

struct F8ShareTextDocument: FileDocument {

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
