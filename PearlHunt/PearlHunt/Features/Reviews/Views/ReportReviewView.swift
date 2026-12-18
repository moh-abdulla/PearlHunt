import SwiftUI

// MARK: - Report Review

struct ReportReviewView: View {

    @Environment(\.dismiss) private var dismiss

    @State private var reason: ReviewReportReason =
        .offensiveOrAbusive

    @State private var showError = false
    @State private var isSubmitting = false

    var contentName: String = "review"

    let onSubmit: (ReviewReportReason) async -> Bool

    var body: some View {

        ZStack(alignment: .bottom) {

            Color(
                hex: 0x1E1A18,
                opacity: 0.45
            )
            .ignoresSafeArea()
            .onTapGesture {
                dismiss()
            }

            VStack(alignment: .leading, spacing: 14) {

                Capsule()
                    .fill(Color.phLine)
                    .frame(width: 40, height: 5)
                    .frame(maxWidth: .infinity)

                Text("Report this \(contentName)")
                    .font(.system(
                        size: 20,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                Text(
                    "Why is this \(contentName) inappropriate? Select a reason below."
                )
                .font(.system(
                    size: 14,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )

                ForEach(
                    ReviewReportReason.allCases,
                    id: \.self
                ) { item in

                    reasonRow(item)
                }

                if showError {

                    Text("Unable to submit report.")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }

                PHButton("Submit report") {

                    guard !isSubmitting else { return }
                    isSubmitting = true
                    Task {
                        let success = await onSubmit(reason)
                        isSubmitting = false
                        if success { dismiss() } else { showError = true }
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 4)
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
            .background {

                UnevenRoundedRectangle(
                    topLeadingRadius: 28,
                    topTrailingRadius: 28
                )
                .fill(Color.phSurface)
                .ignoresSafeArea(edges: .bottom)
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity,
            alignment: .bottom
        )
        .disabled(isSubmitting)
        .interactiveDismissDisabled(isSubmitting)
        .presentationBackground(.clear)
    }

    private func reasonRow(
        _ item: ReviewReportReason
    ) -> some View {

        Button {

            reason = item

        } label: {

            HStack(spacing: 12) {

                Circle()
                    .fill(Color.phSurface)
                    .overlay {

                        Circle()
                            .strokeBorder(
                                reason == item
                                ? Color.phBrand
                                : Color.phInk3,
                                lineWidth: reason == item
                                ? 7
                                : 1.5
                            )
                    }
                    .frame(width: 24, height: 24)

                Text(item.rawValue)
                    .font(.system(
                        size: 16,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                Spacer()
            }
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(
            reason == item ? .isSelected : []
        )
    }
}

// MARK: - Review Moderation Notice

struct ReviewModerationNotice: View {

    let onCancel: () -> Void

    var body: some View {

        HStack(alignment: .top, spacing: 12) {

            ReviewIcon(
                name: "ReviewShield",
                size: 14,
                color: .phInk2
            )
            .frame(width: 36, height: 36)
            .background(
                Color.phSurface,
                in: Circle()
            )

            VStack(alignment: .leading, spacing: 6) {

                Text("Hidden while under review")
                    .font(.system(
                        size: 15,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                Text(
                    "This review was reported and is being checked by our team."
                )
                .font(.system(
                    size: 13,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)
                .fixedSize(
                    horizontal: false,
                    vertical: true
                )

                Button(action: onCancel) {

                    Text("Cancel report")
                        .font(.system(
                            size: 14,
                            weight: .medium,
                            design: .rounded
                        ))
                        .foregroundStyle(Color.phBrand)
                }
                .buttonStyle(.plain)
            }
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
        }
        .padding(14)
        .background(
            Color.phSand,
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(
                    Color.phInk3,
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: [6, 4]
                    )
                )
        }
    }
}

// MARK: - Custom Confirmation Dialog

struct ReviewActionConfirmationView: View {

    @Environment(\.dismiss) private var dismiss

    let title: String
    let message: String
    let confirmTitle: String
    let cancelTitle: String

    let onConfirm: () async -> Void
    @State private var isSubmitting = false

    var body: some View {

        ZStack {

            Color.black.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            VStack(spacing: 16) {

                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 30))
                    .foregroundStyle(Color.phBrand)

                Text(title)
                    .font(.system(
                        size: 20,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk2)
                    .multilineTextAlignment(.center)
                    .fixedSize(
                        horizontal: false,
                        vertical: true
                    )

                PHButton(confirmTitle) {

                    guard !isSubmitting else { return }
                    isSubmitting = true
                    Task {
                        await onConfirm()
                        isSubmitting = false
                        dismiss()
                    }
                }

                PHButton(
                    cancelTitle,
                    kind: .secondary
                ) {
                    dismiss()
                }
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(
                Color.phSurface,
                in: RoundedRectangle(cornerRadius: 24)
            )
            .overlay {

                RoundedRectangle(cornerRadius: 24)
                    .strokeBorder(
                        Color.phLine,
                        lineWidth: 1
                    )
            }
            .shadow(
                color: .black.opacity(0.20),
                radius: 20,
                y: 8
            )
            .padding(.horizontal, 24)
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .disabled(isSubmitting)
        .interactiveDismissDisabled(isSubmitting)
        .presentationBackground(.clear)
    }
}

#Preview {

    ReportReviewView { _ in
        true
    }
}
