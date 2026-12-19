import SwiftUI

/// Admin › Reports: reviews and provider replies reported by explorers or providers (F7).
/// Content with 3 or more reports is already hidden; the admin restores it or removes it.
struct ReviewReportsAdminView: View {
    @Environment(ReviewsStore.self) private var store
    @Environment(SessionStore.self) private var session

    @State private var pending: PendingDecision?
    @State private var savingTarget: ReviewContentTarget?
    @State private var message: String?

    private struct PendingDecision: Identifiable {
        let item: ReportedReview
        let target: ReviewContentTarget
        var id: ReviewContentTarget { target }
    }

    private var actor: ReviewActor? { ReviewActor(user: session.currentUser) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    if let error = store.storageError {
                        MessageBanner(text: error)
                    }
                    if let message {
                        MessageBanner(text: message, style: .success)
                    }
                    if store.isLoading && store.reportedReviews.isEmpty {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xxl)
                    } else if store.reportedReviews.isEmpty {
                        EmptyStateView(systemImage: "checkmark.shield", title: "No reported reviews",
                                       message: "Reviews and replies reported by users will appear here.")
                    } else {
                        ForEach(store.reportedReviews) { item in
                            card(item)
                        }
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.l)
            }
            .refreshable { await load() }
            .task(id: actor?.id) { await load() }
            .phScreenBackground()
            .navigationTitle("Reported reviews")
            .confirmationDialog("Moderation decision", isPresented: isDeciding,
                                titleVisibility: .visible, presenting: pending) { decision in
                decisionButtons(decision)
            } message: { decision in
                Text(decision.target.isReply
                     ? "Restore makes the reply visible again. Remove hides it for everyone."
                     : "Restore makes the review visible again. Removing the review text keeps the rating in the average.")
            }
        }
        .tint(.phBrand)
    }

    private func load() async {
        guard let actor else { return }
        message = nil
        await store.loadReportedReviews(actor: actor)
    }

    // MARK: Card

    private func card(_ item: ReportedReview) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            Text(item.listingTitle)
                .font(.phCaption)
                .foregroundStyle(Color.phInk3)

            if item.reviewReportCount > 0 {
                section(item, target: .review(item.review.id), count: item.reviewReportCount) {
                    HStack {
                        Text(item.review.authorName).font(.phHeadline).foregroundStyle(Color.phInk)
                        Spacer()
                        ReviewStars(rating: item.review.rating)
                    }
                    Text(item.review.comment).font(.phBody).foregroundStyle(Color.phInk)
                }
            }

            if let reply = item.review.reply, item.replyReportCount > 0 {
                if item.reviewReportCount > 0 { Divider() }
                section(item, target: .reply(reply.id), count: item.replyReportCount) {
                    Text("Provider reply to \(item.review.authorName)")
                        .font(.phHeadline).foregroundStyle(Color.phInk)
                    Text(reply.text).font(.phBody).foregroundStyle(Color.phInk)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard()
    }

    private func section<Content: View>(_ item: ReportedReview, target: ReviewContentTarget, count: Int,
                                        @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            HStack(spacing: PHSpacing.xs) {
                TagView(count == 1 ? "1 report" : "\(count) reports", tone: .danger)
                if count >= store.reportThreshold {
                    TagView("Hidden", tone: .pending)
                }
            }
            content()
            if let reasons = item.reasons[target], !reasons.isEmpty {
                Text(reasonSummary(reasons))
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }
            PHButton("Decide", kind: .secondary, systemImage: "shield.lefthalf.filled",
                     isLoading: savingTarget == target) {
                pending = PendingDecision(item: item, target: target)
            }
            .disabled(store.isSaving)
        }
    }

    /// e.g. "Spam or advertising ×2 · Other"
    private func reasonSummary(_ reasons: [ReviewReportReason]) -> String {
        ReviewReportReason.allCases.compactMap { reason in
            let n = reasons.filter { $0 == reason }.count
            return n == 0 ? nil : n == 1 ? reason.rawValue : "\(reason.rawValue) ×\(n)"
        }
        .joined(separator: " · ")
    }

    // MARK: Decision

    private var isDeciding: Binding<Bool> {
        Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })
    }

    @ViewBuilder
    private func decisionButtons(_ decision: PendingDecision) -> some View {
        Button("Restore content") { decide(decision, .restore) }
        if decision.target.isReply {
            Button("Remove reply", role: .destructive) { decide(decision, .removeContent) }
        } else {
            Button("Remove review text, keep rating", role: .destructive) { decide(decision, .removeContent) }
            Button("Remove review and rating", role: .destructive) { decide(decision, .removeReviewAndRating) }
        }
        Button("Cancel", role: .cancel) { pending = nil }
    }

    private func decide(_ decision: PendingDecision, _ choice: ReviewModerationDecision) {
        guard let actor else { return }
        message = nil
        savingTarget = decision.target
        Task {
            let saved = await store.applyModeration(item: decision.item, target: decision.target,
                                                    decision: choice, actor: actor)
            savingTarget = nil
            if saved {
                message = choice == .restore ? "Content restored." : "Content removed."
            }
        }
    }
}

private extension ReviewContentTarget {
    var isReply: Bool {
        if case .reply = self { true } else { false }
    }
}

#Preview {
    ReviewReportsAdminView()
        .environment(ReviewsStore())
        .environment(SessionStore())
}
