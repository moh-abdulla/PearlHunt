import SwiftUI

struct ReplyToReviewView: View {

    @Environment(\.dismiss) private var dismiss

    let review: Review
    let viewModel: ReviewsViewModel
    let onPosted: () -> Void

    @State private var reply: String
    @State private var showValidation = false
    @State private var isSubmitting = false

    init(
        review: Review,
        viewModel: ReviewsViewModel,
        onPosted: @escaping () -> Void
    ) {

        self.review = review
        self.viewModel = viewModel
        self.onPosted = onPosted

        _reply = State(
            initialValue: review.providerReply ?? ""
        )
    }

    var body: some View {

        VStack(spacing: 0) {

            ReviewHeader(
                title: review.providerReply == nil
                    ? "Reply to review"
                    : "Edit reply",
                onBack: {

                    dismiss()
                }
            )

            ScrollView {

                VStack(
                    alignment: .leading,
                    spacing: 14
                ) {

                    originalReview

                    replyField

                    informationCard
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)

            bottomBar
        }
        .disabled(isSubmitting)
        .interactiveDismissDisabled(isSubmitting)
        .phScreenBackground()
        .alert(
            "Unable to post reply",
            isPresented: $showValidation
        ) {

            Button("OK", role: .cancel) {}

        } message: {

            Text(
                viewModel.storageError ?? "Enter a reply of up to 500 characters."
            )
        }
    }

    // MARK: - Original Review

    private var originalReview: some View {

        VStack(alignment: .leading, spacing: 8) {

            HStack {

                ReviewReviewerInfo(
                    review: review,
                    showDate: false,
                    starSize: 14
                )

                Text(review.date)
                    .font(.system(
                        size: 12,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk2)
            }

            Text(review.comment)
                .font(.system(
                    size: 15,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .reviewCardStyle()
    }

    // MARK: - Reply Input

    private var replyField: some View {

        VStack(alignment: .leading, spacing: 6) {

            Text("Your public reply")
                .font(.system(
                    size: 12,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)

            ZStack(alignment: .topLeading) {

                TextEditor(text: $reply)
                    .font(.system(
                        size: 16,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .onChange(of: reply) { _, value in

                        if value.count >
                            viewModel.replyLimit {

                            reply = String(
                                value.prefix(
                                    viewModel.replyLimit
                                )
                            )
                        }
                    }

                if reply.isEmpty {

                    Text("Write your reply...")
                        .font(.system(
                            size: 16,
                            design: .rounded
                        ))
                        .foregroundStyle(Color.phInk3)
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 120)
            .background(
                Color.phSurface,
                in: RoundedRectangle(cornerRadius: 12)
            )
            .overlay {

                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(
                        Color.phInk,
                        lineWidth: 2
                    )
            }

            Text(
                "\(reply.count) / \(viewModel.replyLimit)"
            )
            .font(.system(
                size: 13,
                design: .rounded
            ))
            .foregroundStyle(Color.phInk2)
            .frame(
                maxWidth: .infinity,
                alignment: .trailing
            )
        }
    }

    // MARK: - Information Card

    private var informationCard: some View {

        HStack(alignment: .top, spacing: 10) {

            ReviewIcon(
                name: "ReviewInfo",
                size: 16,
                color: .phInk2
            )

            Text(
                "Replies are public and appear under the review. You can reply once and edit later."
            )
            .font(.system(
                size: 13,
                design: .rounded
            ))
            .foregroundStyle(Color.phInk2)
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .padding(14)
        .background(
            Color.phSand,
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay {

            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(
                    Color.phLine,
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: [5, 4]
                    )
                )
        }
    }

    // MARK: - Bottom Bar

    private var bottomBar: some View {

        VStack(spacing: 0) {

            Rectangle()
                .fill(Color.phLine)
                .frame(height: 1)

            PHButton(
                review.providerReply == nil
                    ? "Post reply"
                    : "Save changes"
            ) {

                guard !isSubmitting else { return }
                isSubmitting = true
                Task {
                    let success = await viewModel.postReply(reviewID: review.id, reply: reply)
                    isSubmitting = false
                    if success { onPosted(); dismiss() } else { showValidation = true }
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .background(
            Color.phSurface.ignoresSafeArea(
                edges: .bottom
            )
        )
    }
}
