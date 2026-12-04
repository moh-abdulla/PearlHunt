import SwiftUI

struct ReviewsHomeView: View {

    @State private var viewModel: ReviewsViewModel

    @State private var replyTarget: Review?
    @State private var reportTarget: Review?
    @State private var postedReviewID: UUID?

    @State private var confirmationTarget:
        ReviewConfirmationRequest?

    @State private var toastMessage: String?
    @State private var toastID = UUID()

    let onOpenListing: (() -> Void)?

    init(
        viewModel: ReviewsViewModel? = nil,
        onOpenListing: (() -> Void)? = nil
    ) {

        _viewModel = State(
            initialValue: viewModel ?? ReviewsViewModel()
        )

        self.onOpenListing = onOpenListing
    }

    var body: some View {

        VStack(spacing: 0) {

            if let id = postedReviewID,
               let review = viewModel.review(withID: id) {

                postedReviewScreen(review)

            } else {

                providerReviewsScreen
            }
        }
        .phScreenBackground()
        .toolbar(.visible, for: .tabBar)

        // MARK: - Reply Screen

        .fullScreenCover(item: $replyTarget) { review in

            ReplyToReviewView(
                review: review,
                viewModel: viewModel,
                onPosted: {

                    postedReviewID = review.id
                    showToast("Reply posted.")
                }
            )
        }

        // MARK: - Report Screen

        .fullScreenCover(item: $reportTarget) { review in

            ReportReviewView { reason in

                let success = viewModel.submitReport(
                    reviewID: review.id,
                    reason: reason
                )

                if success {

                    showToast("Report submitted.")
                }

                return success
            }
        }

        // MARK: - Confirmation Dialog

        .fullScreenCover(
            item: $confirmationTarget
        ) { request in

            ReviewActionConfirmationView(
                title: request.title,
                message: request.message,
                confirmTitle: request.confirmTitle,
                cancelTitle: request.cancelTitle,
                onConfirm: {

                    confirmAction(request)
                }
            )
        }

        // MARK: - Toast

        .overlay(alignment: .bottom) {

            if let toastMessage {

                confirmationToast(toastMessage)
                    .padding(.horizontal, 16)
                    .padding(
                        .bottom,
                        postedReviewID == nil ? 12 : 56
                    )
                    .onTapGesture {

                        self.toastMessage = nil
                    }
            }
        }
        .task(id: toastID) {

            guard toastMessage != nil else {
                return
            }

            try? await Task.sleep(
                for: .seconds(4)
            )

            if !Task.isCancelled {

                toastMessage = nil
            }
        }
    }

    // MARK: - Provider Reviews

    private var providerReviewsScreen: some View {

        VStack(spacing: 0) {

            ReviewHeader(
                title: "Reviews",
                isProvider: true
            )

            ScrollView {

                VStack(
                    alignment: .leading,
                    spacing: 14
                ) {

                    if let onOpenListing {

                        Button(action: onOpenListing) {

                            listingRatingCard
                        }
                        .buttonStyle(.plain)

                    } else {

                        listingRatingCard
                    }

                    filterSection

                    ForEach(
                        viewModel.filteredReviews
                    ) { review in

                        if review.reportReason != nil {

                            ReviewModerationNotice {

                                toastMessage = nil

                                confirmationTarget =
                                    ReviewConfirmationRequest(
                                        reviewID: review.id,
                                        kind: .cancelReport
                                    )
                            }

                        } else {

                            reviewCard(review)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Listing Rating Card

    private var listingRatingCard: some View {

        HStack(spacing: 14) {

            ReviewPotteryThumbnail()

            VStack(alignment: .leading, spacing: 2) {

                Text(viewModel.activityName)
                    .font(.system(
                        size: 15,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)

                ReviewStars(rating: 5)

                Text("\(viewModel.reviewCount) reviews")
                    .font(.system(
                        size: 12,
                        weight: .medium,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk2)
            }

            Spacer(minLength: 0)

            Text(
                String(
                    format: "%.1f",
                    viewModel.averageRating
                )
            )
            .font(.system(
                size: 30,
                weight: .bold,
                design: .rounded
            ))
            .foregroundStyle(Color.phInk)
        }
        .reviewCardStyle()
    }

    // MARK: - Filters

    private var filterSection: some View {

        ScrollView(
            .horizontal,
            showsIndicators: false
        ) {

            HStack(spacing: 8) {

                ForEach(
                    ReviewFilter.allCases,
                    id: \.self
                ) { filter in

                    ReviewFilterChip(
                        title: filter.rawValue,
                        isSelected:
                            viewModel.selectedFilter == filter
                    ) {

                        viewModel.selectedFilter = filter
                    }
                }
            }
        }
    }

    // MARK: - Review Card

    private func reviewCard(
        _ review: Review
    ) -> some View {

        VStack(alignment: .leading, spacing: 8) {

            HStack(spacing: 0) {

                ReviewReviewerInfo(review: review)
                    .contentShape(Rectangle())
                    .onTapGesture {

                        if review.canReply {

                            toastMessage = nil
                            replyTarget = review
                        }
                    }

                Button {

                    toastMessage = nil
                    reportTarget = review

                } label: {

                    ReviewIcon(
                        name: "ReviewFlag",
                        size: 17,
                        color: .phInk2
                    )
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    "Report \(review.reviewerName)'s review"
                )
            }

            Text(review.comment)
                .font(.system(
                    size: 14,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )

            if let reply = review.providerReply {

                ReviewProviderReply(
                    providerName: viewModel.providerName,
                    reply: reply
                )

                replyActions(review)

            } else if review.canReply {

                replyButton(review)
            }
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .reviewCardStyle()
    }

    // MARK: - Reply Button

    private func replyButton(
        _ review: Review
    ) -> some View {

        Button {

            toastMessage = nil
            replyTarget = review

        } label: {

            Text("Reply")
                .font(.system(
                    size: 14,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(
                    Color.phSurface,
                    in: RoundedRectangle(
                        cornerRadius: 10
                    )
                )
                .overlay {

                    RoundedRectangle(
                        cornerRadius: 10
                    )
                    .strokeBorder(
                        Color.phInk,
                        lineWidth: 1.5
                    )
                }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Reply Actions

    private func replyActions(
        _ review: Review
    ) -> some View {

        HStack(spacing: 16) {

            Button {

                toastMessage = nil
                replyTarget = review

            } label: {

                Text("Edit reply")
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phBrand)
            }
            .buttonStyle(.plain)

            Rectangle()
                .fill(Color.phLine)
                .frame(width: 1, height: 14)

            Button {

                toastMessage = nil

                confirmationTarget =
                    ReviewConfirmationRequest(
                        reviewID: review.id,
                        kind: .deleteReply
                    )

            } label: {

                Text("Delete reply")
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phBrand)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Reply Posted Screen

    private func postedReviewScreen(
        _ review: Review
    ) -> some View {

        VStack(spacing: 0) {

            ReviewHeader(
                title: "Reviews",
                onBack: {

                    postedReviewID = nil
                    toastMessage = nil
                }
            )

            ScrollView {

                VStack(
                    alignment: .leading,
                    spacing: 8
                ) {

                    ReviewReviewerInfo(
                        review: review,
                        showDate: false,
                        starSize: 14
                    )

                    Text(review.comment)
                        .font(.system(
                            size: 15,
                            weight: .medium,
                            design: .rounded
                        ))
                        .foregroundStyle(Color.phInk2)

                    if let reply = review.providerReply {

                        ReviewProviderReply(
                            providerName:
                                viewModel.providerName,
                            reply: reply
                        )

                        replyActions(review)

                    } else {

                        replyButton(review)
                    }
                }
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .reviewCardStyle()
                .padding(.horizontal, 20)
                .padding(.top, 6)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Confirm Action

    private func confirmAction(
        _ request: ReviewConfirmationRequest
    ) {

        switch request.kind {

        case .cancelReport:

            if viewModel.cancelReport(
                reviewID: request.reviewID
            ) {

                showToast("Report cancelled.")

            } else {

                showToast("Unable to cancel report.")
            }

        case .deleteReply:

            if viewModel.deleteReply(
                reviewID: request.reviewID
            ) {

                if postedReviewID == request.reviewID {

                    postedReviewID = nil
                }

                showToast("Reply deleted.")

            } else {

                showToast("Unable to delete reply.")
            }
        }
    }

    // MARK: - Toast Message

    private func showToast(_ message: String) {

        toastMessage = message
        toastID = UUID()
    }

    private func confirmationToast(
        _ message: String
    ) -> some View {

        HStack(spacing: 10) {

            ReviewIcon(
                name: "ReviewCheck",
                size: 18,
                color: .phSurface
            )

            Text(message)
                .font(.system(
                    size: 14,
                    design: .rounded
                ))
                .foregroundStyle(Color.phSurface)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            Color.phInk,
            in: RoundedRectangle(cornerRadius: 16)
        )
        .shadow(
            color: .black.opacity(0.16),
            radius: 15,
            y: 8
        )
    }
}

// MARK: - Confirmation Request

private struct ReviewConfirmationRequest: Identifiable {

    enum Kind {

        case cancelReport
        case deleteReply
    }

    let id = UUID()
    let reviewID: UUID
    let kind: Kind

    var title: String {

        switch kind {

        case .cancelReport:
            return "Cancel report?"

        case .deleteReply:
            return "Delete reply?"
        }
    }

    var message: String {

        switch kind {

        case .cancelReport:
            return "The review will become visible again."

        case .deleteReply:
            return "Your reply will be removed from this review."
        }
    }

    var confirmTitle: String {

        switch kind {

        case .cancelReport:
            return "Cancel report"

        case .deleteReply:
            return "Delete reply"
        }
    }

    var cancelTitle: String {

        switch kind {

        case .cancelReport:
            return "Keep report"

        case .deleteReply:
            return "Keep reply"
        }
    }
}

#Preview {

    ReviewsHomeView()
}
