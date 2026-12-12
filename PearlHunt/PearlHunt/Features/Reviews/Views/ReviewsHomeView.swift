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
            initialValue:viewModel ?? ReviewsViewModel()
        )

        self.onOpenListing = onOpenListing
    }

    var body: some View {

        VStack(spacing: 0) {

            if let id = postedReviewID,

               let review = viewModel.review(
                   withID: id
               ),

               review.contentStatus == .visible {

                postedReviewScreen(review)

            } else {

                providerReviewsScreen
            }
        }
        .phScreenBackground()
        .toolbar(.visible, for: .tabBar)
        .task(id: viewModel.loadingKey) { await viewModel.refreshSelectedListing() }

        // MARK: - Reply Screen

        .fullScreenCover(
            item: $replyTarget
        ) { review in

            ReplyToReviewView(
                review: review,
                viewModel: viewModel,
                onPosted: {

                    postedReviewID = review.id

                    showToast(
                        review.providerReply == nil
                            ? "Reply posted."
                            : "Reply updated."
                    )
                }
            )
        }

        // MARK: - Report Screen

        .fullScreenCover(
            item: $reportTarget
        ) { review in

            ReportReviewView { reason in

                let success =
                    await viewModel.submitReport(
                        reviewID: review.id,
                        reason: reason
                    )

                if success {

                    showToast(
                        "Report submitted."
                    )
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

                    await confirmAction(request)
                }
            )
        }

        // MARK: - Toast

        .overlay(alignment: .bottom) {

            if let toastMessage {

                confirmationToast(
                    toastMessage
                )
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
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

    // MARK: - Provider Reviews Screen

    private var providerReviewsScreen: some View {

        VStack(spacing: 0) {

            ReviewHeader(
                title: "Reviews",
                isProvider: true
            )

            if viewModel.myListings.isEmpty {

                emptyState(
                    icon: "calendar.badge.plus",
                    title: "No listings yet",
                    message:
                        "Your activities will appear here once you create a listing."
                )

            } else {

                ScrollView {

                    VStack(
                        alignment: .leading,
                        spacing: 14
                    ) {

                        listingSelector

                        if let onOpenListing {

                            Button(
                                action: onOpenListing
                            ) {

                                listingRatingCard
                            }
                            .buttonStyle(.plain)

                        } else {

                            listingRatingCard
                        }

                        filterSection

                        if viewModel.isBusy {
                            ProgressView().frame(maxWidth: .infinity)
                        } else if let error = viewModel.storageError {
                            VStack(spacing: 8) {
                                Text(error).font(.phFootnote).foregroundStyle(Color.phBrand)
                                Button("Retry") { Task { await viewModel.refreshSelectedListing() } }
                            }
                        } else if viewModel.filteredReviews
                            .isEmpty {

                            emptyState(
                                icon: "star.bubble",
                                title: "No reviews yet",
                                message:
                                    "Customer reviews will appear here once they are submitted."
                            )
                            .frame(
                                minHeight: 240
                            )

                        } else {

                            ForEach(
                                viewModel.filteredReviews
                            ) { review in

                                switch review.contentStatus {

                                case .visible:

                                    reviewCard(review)

                                case .underReview:

                                    moderationNotice(
                                        review,
                                        removed: false
                                    )

                                case .removed:

                                    moderationNotice(
                                        review,
                                        removed: true
                                    )
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
                    .padding(.bottom, 20)
                }
                .scrollIndicators(.hidden)
                .refreshable { await viewModel.refreshSelectedListing() }
            }
        }
    }

    // MARK: - Listing Selector

    private var listingSelector: some View {

        VStack(
            alignment: .leading,
            spacing: 6
        ) {

            Text("My listings")
                .font(.system(
                    size: 13,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)

            Menu {

                ForEach(
                    viewModel.myListings
                ) { listing in

                    Button {

                        viewModel.selectListing(
                            listing.id
                        )

                        postedReviewID = nil

                    } label: {

                        if listing.id ==
                            viewModel.selectedListing?.id {

                            Label(
                                listing.title,
                                systemImage: "checkmark"
                            )

                        } else {

                            Text(listing.title)
                        }
                    }
                }

            } label: {

                HStack {

                    Text(viewModel.activityName)
                        .font(.system(
                            size: 15,
                            weight: .medium,
                            design: .rounded
                        ))
                        .lineLimit(1)

                    Spacer()

                    Image(
                        systemName: "chevron.down"
                    )
                    .font(.system(size: 12))
                }
                .foregroundStyle(Color.phInk)
                .padding(14)
                .background(
                    Color.phSurface,
                    in: RoundedRectangle(
                        cornerRadius: 12
                    )
                )
                .overlay {

                    RoundedRectangle(
                        cornerRadius: 12
                    )
                    .strokeBorder(
                        Color.phLine,
                        lineWidth: 1
                    )
                }
            }
        }
    }

    // MARK: - Listing Rating Card

    private var listingRatingCard: some View {

        HStack(spacing: 14) {

            Image(
                systemName: "calendar"
            )
            .font(.system(size: 24))
            .foregroundStyle(Color.phInk2)
            .frame(width: 60, height: 60)
            .background(
                Color.phSand,
                in: RoundedRectangle(
                    cornerRadius: 12
                )
            )

            VStack(
                alignment: .leading,
                spacing: 4
            ) {

                Text(viewModel.activityName)
                    .font(.system(
                        size: 15,
                        weight: .medium,
                        design: .rounded
                    ))
                    .lineLimit(2)
                    .foregroundStyle(Color.phInk)

                ReviewStars(
                    rating: viewModel.averageRating ?? 0
                )

                Text(
                    "\(viewModel.reviewCount) ratings"
                )
                .font(.system(
                    size: 12,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)
            }

            Spacer(minLength: 0)

            Text(
                viewModel.averageRating.map {
                    String(
                        format: "%.1f",
                        $0
                    )
                } ?? "—"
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

    // MARK: - Review Filters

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
                            viewModel.selectedFilter
                            == filter
                    ) {

                        viewModel.selectedFilter =
                            filter
                    }
                }
            }
        }
    }

    // MARK: - Review Card

    private func reviewCard(
        _ review: Review
    ) -> some View {

        VStack(
            alignment: .leading,
            spacing: 8
        ) {

            HStack(spacing: 0) {

                ReviewReviewerInfo(
                    review: review
                )

                // Hidden once an admin has decided on this provider's report.
                if review.canReport {

                    Button {

                        toastMessage = nil

                        if review.hasReported {

                            requestCancelReport(
                                review
                            )

                        } else {

                            reportTarget = review
                        }

                    } label: {

                        ReviewIcon(
                            name: "ReviewFlag",
                            size: 17,
                            color: review.hasReported
                                ? .phBrand
                                : .phInk2
                        )
                        .frame(
                            width: 44,
                            height: 44
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(
                        review.hasReported
                            ? "Cancel report"
                            : "Report review"
                    )
                }
            }

            if review.isReviewEdited {

                Text("Edited")
                    .font(.system(
                        size: 11,
                        design: .rounded
                    ))
                    .italic()
                    .foregroundStyle(Color.phInk2)
            }

            Text(review.comment)
                .font(.system(
                    size: 14,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

            if let photoData = review.photoData {
                ReviewPhotoView(data: photoData)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, 6)
            }

            if review.hasReported {

                HStack(spacing: 10) {

                    Text("Reported")
                        .font(.system(
                            size: 12,
                            weight: .medium,
                            design: .rounded
                        ))
                        .foregroundStyle(Color.phInk2)

                    Button("Cancel report") {

                        requestCancelReport(review)
                    }
                    .font(.system(
                        size: 12,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phBrand)
                    .buttonStyle(.plain)
                }
            }

            if let reply = review.providerReply {

                ReviewProviderReply(
                    providerName:
                        viewModel.providerName,
                    reply: reply,
                    isEdited:
                        review.isReplyEdited
                )

                if review.canReply {

                    replyActions(review)
                }

            } else if review.replyStatus
                        == .underReview {

                replyNotice(
                    "Reply hidden while under review."
                )

            } else if review.replyStatus
                        == .removed {

                replyNotice(
                    "Reply removed."
                )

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

    // MARK: - Moderation Notice

    private func moderationNotice(
        _ review: Review,
        removed: Bool
    ) -> some View {

        HStack(
            alignment: .top,
            spacing: 12
        ) {

            ReviewIcon(
                name: "ReviewShield",
                size: 16,
                color: .phInk2
            )
            .frame(width: 36, height: 36)
            .background(
                Color.phSurface,
                in: Circle()
            )

            VStack(
                alignment: .leading,
                spacing: 6
            ) {

                Text(
                    removed
                        ? "Review content removed"
                        : "Hidden while under review"
                )
                .font(.system(
                    size: 15,
                    weight: .medium,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

                Text(
                    removed
                        ? "The comment is no longer available."
                        : "This review is awaiting moderation."
                )
                .font(.system(
                    size: 13,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)

                if review.hasReported
                    && !removed {

                    Button("Cancel report") {

                        requestCancelReport(
                            review
                        )
                    }
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phBrand)
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            Color.phSand,
            in: RoundedRectangle(
                cornerRadius: 18
            )
        )
        .overlay {

            RoundedRectangle(
                cornerRadius: 18
            )
            .strokeBorder(
                Color.phInk3,
                style: StrokeStyle(
                    lineWidth: 1,
                    dash: [6, 4]
                )
            )
        }
    }

    private func replyNotice(
        _ message: String
    ) -> some View {

        Label(
            message,
            systemImage: "shield"
        )
        .font(.system(
            size: 13,
            design: .rounded
        ))
        .foregroundStyle(Color.phInk2)
        .padding(12)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .background(
            Color.phSand,
            in: RoundedRectangle(
                cornerRadius: 12
            )
        )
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

    // MARK: - Edit and Delete Reply

    private func replyActions(
        _ review: Review
    ) -> some View {

        HStack(spacing: 16) {

            Button("Edit reply") {

                toastMessage = nil
                replyTarget = review
            }

            Rectangle()
                .fill(Color.phLine)
                .frame(width: 1, height: 14)

            Button("Delete reply") {

                toastMessage = nil

                confirmationTarget =
                    ReviewConfirmationRequest(
                        reviewID: review.id,
                        kind: .deleteReply
                    )
            }
        }
        .font(.system(
            size: 14,
            design: .rounded
        ))
        .foregroundStyle(Color.phBrand)
        .buttonStyle(.plain)
    }

    // MARK: - Posted Reply Screen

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

                reviewCard(review)
                    .padding(.horizontal, 20)
                    .padding(.top, 6)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Empty State

    private func emptyState(
        icon: String,
        title: String,
        message: String
    ) -> some View {

        VStack(spacing: 12) {

            Image(systemName: icon)
                .font(.system(size: 32))
                .foregroundStyle(Color.phInk2)
                .frame(width: 72, height: 72)
                .background(
                    Color.phSand,
                    in: Circle()
                )

            Text(title)
                .font(.system(
                    size: 20,
                    weight: .semibold,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

            Text(message)
                .font(.system(
                    size: 14,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }

    // MARK: - Request Report Cancellation

    private func requestCancelReport(
        _ review: Review
    ) {

        toastMessage = nil

        confirmationTarget =
            ReviewConfirmationRequest(
                reviewID: review.id,
                kind: .cancelReport
            )
    }

    // MARK: - Confirmation Actions

    private func confirmAction(
        _ request: ReviewConfirmationRequest
    ) async {

        switch request.kind {

        case .cancelReport:

            let success =
                await viewModel.cancelReport(
                    reviewID: request.reviewID
                )

            showToast(
                success
                    ? "Report cancelled."
                    : "Unable to cancel report."
            )

        case .deleteReply:

            let success =
                await viewModel.deleteReply(
                    reviewID: request.reviewID
                )

            if success {

                postedReviewID = nil
            }

            showToast(
                success
                    ? "Reply deleted."
                    : "Unable to delete reply."
            )
        }
    }

    // MARK: - Toast

    private func showToast(
        _ message: String
    ) {

        toastMessage = message
        toastID = UUID()
    }

    private func confirmationToast(
        _ message: String
    ) -> some View {

        HStack(spacing: 10) {

            ReviewIcon(
                name: "ReviewInfo",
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
            in: RoundedRectangle(
                cornerRadius: 16
            )
        )
        .shadow(
            color: .black.opacity(0.16),
            radius: 15,
            y: 8
        )
    }
}

// MARK: - Confirmation Request

private struct ReviewConfirmationRequest:
    Identifiable {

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

            return "Your report will be withdrawn."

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
