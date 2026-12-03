import SwiftUI

// F7 - Reviews, Ratings & Content Reporting

struct ReviewsHomeView: View {

    @State private var viewModel = ReviewsViewModel()

    @State private var replyTarget: F7Review?
    @State private var postedReviewID: UUID?
    @State private var showToast = false
    @State private var toastToken = UUID()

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
        .fullScreenCover(item: $replyTarget) { review in

            ReplyToReviewView(
                review: review,
                viewModel: viewModel,
                onPosted: {

                    postedReviewID = review.id
                    showToast = true
                    toastToken = UUID()
                }
            )
        }
        .overlay(alignment: .bottom) {

            if showToast {

                successToast
                    .padding(.horizontal, PHSpacing.m)
                    .padding(.bottom, PHSpacing.xl)
            }
        }
        .task(id: toastToken) {

            guard showToast else { return }

            try? await Task.sleep(
                for: .seconds(4)
            )

            if !Task.isCancelled {
                showToast = false
            }
        }
    }

    // MARK: - Main Reviews Screen

    private var providerReviewsScreen: some View {

        VStack(spacing: 0) {

            F7Header(
                title: "Reviews",
                isProvider: true
            )

            ScrollView {

                VStack(
                    alignment: .leading,
                    spacing: 14
                ) {

                    listingRatingCard

                    filterSection

                    ForEach(
                        viewModel.filteredReviews
                    ) { review in

                        reviewCard(review)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.top, 6)
                .padding(.bottom, PHSpacing.l)
            }
            .scrollIndicators(.hidden)
        }
    }

    // MARK: - Listing Rating Card

    private var listingRatingCard: some View {

        HStack(spacing: 14) {

            F7PotteryThumbnail()

            VStack(alignment: .leading, spacing: 2) {

                Text(viewModel.activityName)
                    .font(.phCallout)
                    .foregroundStyle(Color.phInk)

                F7Stars(rating: 5)

                Text("\(viewModel.reviewCount) reviews")
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)
            }

            Spacer(minLength: 0)

            Text(
                String(
                    format: "%.1f",
                    viewModel.averageRating
                )
            )
            .font(.phDisplay)
            .foregroundStyle(Color.phInk)
        }
        .phCard(padding: 14)
    }

    // MARK: - Filters

    private var filterSection: some View {

        ScrollView(
            .horizontal,
            showsIndicators: false
        ) {

            HStack(spacing: 8) {

                ForEach(
                    F7ReviewFilter.allCases,
                    id: \.self
                ) { filter in

                    ChipView(
                        filter.rawValue,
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
        _ review: F7Review
    ) -> some View {

        VStack(alignment: .leading, spacing: 8) {

            HStack(spacing: 0) {

                F7ReviewerInfo(review: review)

                // Reporting will be implemented
                // in the next F7 increment.

                Button {} label: {

                    F7Icon(
                        name: "F7Flag",
                        size: 17,
                        color: .phInk2
                    )
                    .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .disabled(true)
                .accessibilityLabel(
                    "Report review, not available yet"
                )
            }

            Text(review.comment)
                .font(.phSubhead)
                .foregroundStyle(Color.phInk)

            if let reply = review.providerReply {

                F7ProviderReply(
                    providerName: viewModel.providerName,
                    reply: reply
                )

                editReplyButton(review)

            } else if review.canReply {

                Button {

                    replyTarget = review

                } label: {

                    Text("Reply")
                        .font(.phCallout)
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
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .phCard(padding: 14)
    }

    // MARK: - Reply Posted Screen

    private func postedReviewScreen(
        _ review: F7Review
    ) -> some View {

        VStack(spacing: 0) {

            F7Header(
                title: "Reviews",
                onBack: {

                    postedReviewID = nil
                    showToast = false
                }
            )

            ScrollView {

                VStack(alignment: .leading, spacing: 8) {

                    F7ReviewerInfo(
                        review: review,
                        showDate: false,
                        starSize: 14
                    )

                    Text(review.comment)
                        .font(.phCallout)
                        .foregroundStyle(Color.phInk2)

                    if let reply = review.providerReply {

                        F7ProviderReply(
                            providerName: viewModel.providerName,
                            reply: reply
                        )
                    }

                    editReplyButton(review)
                }
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )
                .phCard(padding: 14)
                .padding(.horizontal, PHSpacing.l)
                .padding(.top, 6)
            }
        }
    }

    // MARK: - Edit Reply

    private func editReplyButton(
        _ review: F7Review
    ) -> some View {

        Button {

            showToast = false
            replyTarget = review

        } label: {

            Text("Edit reply")
                .font(.phSubhead)
                .foregroundStyle(Color.phBrand)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Success Message

    private var successToast: some View {

        HStack(spacing: 10) {

            F7Icon(
                name: "F7Check",
                size: 18,
                color: .phBackground
            )

            Text("Reply posted.")
                .font(.phSubhead)
                .foregroundStyle(Color.phBackground)

            Spacer()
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

#Preview {
    ReviewsHomeView()
}
