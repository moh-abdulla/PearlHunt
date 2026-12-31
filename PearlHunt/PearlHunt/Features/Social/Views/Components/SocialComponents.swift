import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

// MARK: - Post and Comment Options

struct F8ContentOptions: View {

    let content: String
    let isMine: Bool
    let canReport: Bool
    let alreadyReported: Bool

    let onClose: () -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void
    let onReport: (F8ReportReason?) -> Void
    var canEdit: Bool = true
    var onBlock: (() -> Void)? = nil
    var editTitle: String? = nil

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

                if canEdit {
                    F8ActionButton(
                        title: editTitle ?? (content == "post"
                        ? "Edit caption & visibility"
                        : "Edit comment"),
                        primary: false,
                        action: onEdit
                    )
                }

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

                if let onBlock {
                    F8ActionButton(title: "Block user", primary: false, action: onBlock)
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

struct F8ActionButton: View {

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

struct F8PageHeader: View {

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

