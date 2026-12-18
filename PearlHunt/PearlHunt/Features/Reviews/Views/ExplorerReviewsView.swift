import SwiftUI

struct ExplorerReviewsView: View {

    @Environment(\.dismiss)
    private var dismiss

    let store: ReviewsStore
    let listing: ReviewListing
    let actor: ReviewActor
    let hasAttended: Bool

    @State private var editor: ReviewEditorRequest?
    @State private var deleteTarget: ActivityReview?
    @State private var reportTarget: ExplorerReportRequest?
    @State private var cancelReportTarget: ExplorerReportRequest?
    @State private var message: String?

    // MARK: - Confirmation Toast

    private func confirmationToast(
        _ message: String
    ) -> some View {

        HStack(spacing: 10) {

            ReviewIcon(
                name: message.hasPrefix("Unable")
                    ? "ReviewInfo"
                    : "ReviewCheck",
                size: 18,
                color: .white
            )

            Text(message)
                .font(.system(
                    size: 14,
                    design: .rounded
                ))
                .foregroundStyle(.white)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            Color.black.opacity(0.92),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .shadow(
            color: .black.opacity(0.16),
            radius: 15,
            y: 8
        )
    }

    // MARK: - Reviews

    private var reviews: [ActivityReview] {

        store.reviews(for: listing.id)
            .filter { !$0.ratingRemoved }
            .sorted {
                $0.createdAt > $1.createdAt
            }
    }

    private var summary: (average: Double?, count: Int) {

        store.ratingSummary(
            for: listing.id
        )
    }

    private var myReview: ActivityReview? {

        store.reviews(for: listing.id).first {
            $0.authorID == actor.id
        }
    }

    private var canWriteReview: Bool {

        hasAttended
        && !store.isLoading
        && !store.isSaving
        && listing.providerID != actor.id
        && myReview == nil
        && (
            actor.role == .explorer
            || actor.role == .provider
        )
    }

    // MARK: - Body

    var body: some View {

        VStack(spacing: 0) {

            ReviewHeader(
                title: "Reviews",
                onBack: {
                    dismiss()
                }
            )

            ScrollView {

                VStack(
                    alignment: .leading,
                    spacing: 14
                ) {

                    ratingSummaryCard

                    writeReviewButton

                    if store.isLoading {
                        ProgressView().frame(maxWidth: .infinity)
                    } else if let error = store.storageError {
                        VStack(spacing: 8) {
                            Text(error).font(.phFootnote).foregroundStyle(Color.phBrand)
                            Button("Retry") { Task { await store.refresh(listing: listing, actor: actor) } }
                        }
                    } else if reviews.isEmpty {

                        emptyState

                    } else {

                        ForEach(reviews) { review in

                            reviewCard(review)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
            .scrollIndicators(.hidden)
            .refreshable { await store.refresh(listing: listing, actor: actor) }
        }
        .phScreenBackground()
        .task(id: actor.id + ":" + listing.id) {
            await store.refresh(listing: listing, actor: actor)
        }
        .overlay(alignment: .bottom) {

            if let message {

                confirmationToast(message)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
                    .onTapGesture {

                        self.message = nil
                    }
            }
        }
        .task(id: message) {

            guard message != nil else {
                return
            }

            do {

                try await Task.sleep(for: .seconds(4))

                self.message = nil

            } catch {
                return
            }
        }

        // MARK: - Write or Edit

        .fullScreenCover(item: $editor) { request in

            WriteReviewView(
                listing: listing,
                existingReview: request.review,
                hasAttended: hasAttended,
                characterLimit: store.reviewTextLimit,
                onSave: { rating, comment, photoData in

                    if let review = request.review {

                        let success = await store.saveEditedReview(
                            id: review.id,
                            actor: actor,
                            rating: rating,
                            comment: comment,
                            photoData: photoData
                        )

                        if success {

                            message = "Review updated."
                        }

                        return success

                    } else {

                        let success = await store.saveNewReview(
                            listingID: listing.id,
                            actor: actor,
                            rating: rating,
                            comment: comment,
                            hasAttended: hasAttended,
                            photoData: photoData
                        )

                        if success {

                            message = "Review submitted."
                        }

                        return success
                    }
                }
            )
        }

        // MARK: - Delete Confirmation

        .fullScreenCover(
            item: $deleteTarget
        ) { review in

            ReviewActionConfirmationView(
                title: "Delete review?",
                message:
                    "Your review and rating will be removed.",
                confirmTitle: "Delete review",
                cancelTitle: "Keep review",
                onConfirm: {

                    let success = await store.removeReview(
                        id: review.id,
                        actor: actor
                    )

                    message = success
                        ? "Review deleted."
                        : "Unable to delete review."
                }
            )
        }

        // MARK: - Submit Report

        .fullScreenCover(
            item: $reportTarget
        ) { request in

            ReportReviewView(
                contentName: request.contentName,
                onSubmit: { reason in

                    let success = await store.sendReport(
                        target: request.target,
                        actor: actor,
                        reason: reason
                    )

                    if success {
                        message = "Report submitted."
                    }

                    return success
                }
            )
        }

        // MARK: - Cancel Report

        .fullScreenCover(
            item: $cancelReportTarget
        ) { request in

            ReviewActionConfirmationView(
                title: "Cancel report?",
                message:
                    "Your report will be withdrawn.",
                confirmTitle: "Cancel report",
                cancelTitle: "Keep report",
                onConfirm: {

                    let success = await store.withdrawReport(
                        target: request.target,
                        actor: actor
                    )

                    message = success
                        ? "Report cancelled."
                        : "Unable to cancel report."
                }
            )
        }
    }




    // MARK: - Rating Summary

    private var ratingSummaryCard: some View {

        HStack(alignment: .center, spacing: 10) {

            VStack(alignment: .leading, spacing: 5) {

                Text(
                    summary.average.map {
                        String(format: "%.1f", $0)
                    } ?? "—"
                )
                .font(.system(
                    size: 36,
                    weight: .bold,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)


                ReviewStars(
                    rating: summary.average ?? 0,
                    size: 11
                )

                Text(summary.count == 1 ? "1 review" : "\(summary.count) reviews")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.phInk2)
            }
            .frame(width: 68, alignment: .leading)

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(
                        .flexible(minimum: 0),
                        spacing: 5
                    ),
                    count: 5
                ),
                alignment: .leading,
                spacing: 10
            ) {

                ForEach(
                    [5.0, 4.5, 4.0, 3.5, 3.0,
                     2.5, 2.0, 1.5, 1.0, 0.5],
                    id: \.self
                ) { rating in

                    ratingTile(rating)
                }
            }
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .reviewCardStyle()
    }

    // MARK: - Rating Tile

    private func ratingTile(
        _ rating: Double
    ) -> some View {

        let count = reviews.filter {
            $0.rating == rating
        }.count

        let fraction = summary.count == 0
            ? 0.0
            : Double(count) / Double(summary.count)

        return VStack(spacing: 3) {

            HStack(spacing: 2) {

                Text(String(format: "%.1f", rating))
                    .font(.system(
                        size: 18,
                        weight: .semibold,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                ReviewIcon(
                    name: "ReviewEmptyStar",
                    size: 9,
                    color: .phStar
                )
            }
            .frame(maxWidth: .infinity, alignment: .center)

            Text("\(count)")
                .font(.system(
                    size: 11,
                    weight: .medium
                ))
                .foregroundStyle(Color.phInk2)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .center)

            GeometryReader { geometry in

                ZStack(alignment: .leading) {

                    Capsule()
                        .fill(Color.phLine)

                    Capsule()
                        .fill(Color.phStar)
                        .frame(
                            width: geometry.size.width
                                * CGFloat(fraction)
                        )
                }
            }
            .frame(height: 3)

            Text(
                fraction == 0
                    ? "0%"
                    : String(
                        format: "%.1f%%",
                        fraction * 100
                    )
            )
            .font(.system(size: 10))
            .foregroundStyle(Color.phInk2)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        .frame(
            maxWidth: .infinity,
            alignment: .center
        )
    }
    // MARK: - Write Review Button

    private var writeReviewButton: some View {

        VStack(
            alignment: .leading,
            spacing: 6
        ) {

            if listing.providerID == actor.id {

                Text(
                    "You cannot review your own activity."
                )
                .font(.system(size: 13))
                .foregroundStyle(Color.phInk2)

            } else if myReview != nil {

                Text(
                    "You have already reviewed this activity."
                )
                .font(.system(size: 13))
                .foregroundStyle(Color.phInk2)

            } else {

                PHButton("Write a review") {

                    editor = ReviewEditorRequest(
                        review: nil
                    )
                }
                .disabled(!canWriteReview)

                if !hasAttended {

                    Text(
                        "You can write a review after attending this activity."
                    )
                    .font(.system(size: 13))
                    .foregroundStyle(Color.phInk2)
                }
            }
        }
    }

    // MARK: - Review Card

    private func reviewCard(
        _ review: ActivityReview
    ) -> some View {

        let target =
            ReviewContentTarget.review(review.id)

        let status =
            store.status(of: target)

        let isOwner =
            review.authorID == actor.id

        let hasReported = store.hasReported(
            target,
            actorID: actor.id
        )

        return VStack(
            alignment: .leading,
            spacing: 10
        ) {

            if status == .visible {

                HStack(spacing: 0) {

                    reviewerInformation(review)

                    if !isOwner,
                       !store.wasReportDecided(target, actorID: actor.id) {

                        reportButton(
                            target: target,
                            contentName: "review"
                        )
                    }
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


                if hasReported {

                    reportedLabel(
                        target: target,
                        contentName: "review"
                    )
                }

                if let reply = review.reply {

                    providerReplyCard(reply)
                }

                if isOwner {

                    HStack(spacing: 16) {

                        Button("Edit review") {

                            editor = ReviewEditorRequest(
                                review: review
                            )
                        }

                        Button("Delete review") {

                            deleteTarget = review
                        }
                    }
                    .font(.system(
                        size: 14,
                        design: .rounded
                    ))
                    .foregroundStyle(Color.phBrand)
                    .buttonStyle(.plain)
                }

            } else {

                hiddenContentNotice(
                    status: status,
                    contentName: "review"
                )

                if hasReported
                    && status == .underReview {

                    reportedLabel(
                        target: target,
                        contentName: "review"
                    )
                }

                if let reply = review.reply,

                   store.hasReported(
                       .reply(reply.id),
                       actorID: actor.id
                   ) {

                    reportedLabel(
                        target: .reply(reply.id),
                        contentName: "reply"
                    )
                }
            }
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .reviewCardStyle()
    }

    // MARK: - Provider Reply Card

    private func providerReplyCard(
        _ reply: ProviderReviewReply
    ) -> some View {

        let target =
            ReviewContentTarget.reply(reply.id)

        let status =
            store.status(of: target)

        let hasReported = store.hasReported(
            target,
            actorID: actor.id
        )

        return VStack(
            alignment: .leading,
            spacing: 6
        ) {

            if status == .visible {

                HStack(alignment: .top) {

                    ReviewProviderReply(
                        providerName:
                            listing.providerName,
                        reply: reply.text,
                        isEdited:
                            reply.editedAt != nil
                    )

                    if reply.authorID != actor.id,
                       !store.wasReportDecided(target, actorID: actor.id) {

                        reportButton(
                            target: target,
                            contentName: "reply"
                        )
                    }
                }

            } else {

                hiddenContentNotice(
                    status: status,
                    contentName: "reply"
                )
            }

            if hasReported
                && status != .removed {

                reportedLabel(
                    target: target,
                    contentName: "reply"
                )
            }
        }
    }

    // MARK: - Report Button

    private func reportButton(
        target: ReviewContentTarget,
        contentName: String
    ) -> some View {

        let hasReported = store.hasReported(
            target,
            actorID: actor.id
        )

        return Button {

            message = nil

            let request = ExplorerReportRequest(
                target: target,
                contentName: contentName
            )

            if hasReported {

                cancelReportTarget = request

            } else {

                reportTarget = request
            }

        } label: {

            ReviewIcon(
                name: "ReviewFlag",
                size: 17,
                color: hasReported
                    ? .phBrand
                    : .phInk2
            )
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            hasReported
                ? "Cancel report"
                : "Report \(contentName)"
        )
    }

    // MARK: - Reported Label

    private func reportedLabel(
        target: ReviewContentTarget,
        contentName: String
    ) -> some View {

        HStack(spacing: 10) {

            Text(
                contentName == "reply"
                    ? "Reply reported"
                    : "Review reported"
            )
            .font(.system(
                size: 12,
                weight: .medium
            ))
            .foregroundStyle(Color.phInk2)

            Button("Cancel report") {

                message = nil

                cancelReportTarget =
                    ExplorerReportRequest(
                        target: target,
                        contentName: contentName
                    )
            }
            .font(.system(size: 12))
            .foregroundStyle(Color.phBrand)
            .buttonStyle(.plain)
        }
    }

    // MARK: - Hidden Content Notice

    private func hiddenContentNotice(
        status: ReviewContentStatus,
        contentName: String
    ) -> some View {

        HStack(
            alignment: .top,
            spacing: 10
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
                spacing: 4
            ) {

                Text(
                    status == .underReview
                        ? "Hidden while under review"
                        : "Content removed"
                )
                .font(.system(
                    size: 14,
                    weight: .medium
                ))
                .foregroundStyle(Color.phInk)

                Text(
                    status == .underReview
                        ? "This \(contentName) is awaiting moderation."
                        : "This \(contentName) is no longer available."
                )
                .font(.system(size: 13))
                .foregroundStyle(Color.phInk2)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(
            Color.phSand,
            in: RoundedRectangle(
                cornerRadius: 12
            )
        )
        .overlay {

            RoundedRectangle(
                cornerRadius: 12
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

    // MARK: - Reviewer Information

    private func reviewerInformation(
        _ review: ActivityReview
    ) -> some View {

        let initials = review.authorName
            .split(separator: " ")
            .prefix(2)
            .compactMap { $0.first }
            .map { String($0) }
            .joined()
            .uppercased()

        return HStack(spacing: 10) {

            ReviewAvatar(initials: initials)

            VStack(
                alignment: .leading,
                spacing: 4
            ) {

                HStack(spacing: 6) {

                    Text(review.authorName)
                        .font(.system(
                            size: 15,
                            weight: .medium,
                            design: .rounded
                        ))
                        .foregroundStyle(Color.phInk)

                    if review.editedAt != nil {

                        Text("Edited")
                            .font(.system(size: 11))
                            .italic()
                            .foregroundStyle(Color.phInk2)
                    }
                }

                HStack(spacing: 6) {

                    ReviewStars(
                        rating: review.rating
                    )

                    Text(
                        review.createdAt.formatted(
                            .dateTime.day()
                                .month(.abbreviated)
                        )
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(Color.phInk2)
                }
            }

            Spacer()
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {

        VStack(spacing: 12) {

            Image(systemName: "star.bubble")
                .font(.system(size: 32))
                .foregroundStyle(Color.phInk2)

            Text("No reviews yet")
                .font(.system(
                    size: 18,
                    weight: .semibold,
                    design: .rounded
                ))
                .foregroundStyle(Color.phInk)

            Text("Be the first to review this activity.")
                .font(.system(size: 14))
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
        }
        .padding(30)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Review Editor Request

// MARK: - Report Request

private struct ExplorerReportRequest: Identifiable {

    let id = UUID()
    let target: ReviewContentTarget
    let contentName: String
}

// MARK: - Review Editor Request

private struct ReviewEditorRequest: Identifiable {

    let id = UUID()
    let review: ActivityReview?
}
