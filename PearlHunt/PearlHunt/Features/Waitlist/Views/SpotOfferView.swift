import SwiftUI

/// Opened from the "Spot available" notification (or the waitlist card): a 15-minute countdown
/// and the booking summary. When the time runs out it turns into Offer expired.
struct SpotOfferView: View {
    let entryId: String

    @Environment(WaitlistStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var isConfirming = false
    @State private var isDeclining = false
    @State private var hasExpired = false
    @State private var errorMessage: String?
    @State private var findAnotherTime = false

    private var entry: WaitlistEntry? { store.entry(id: entryId) }

    var body: some View {
        NavigationStack {
            Group {
                if let entry {
                    if hasExpired || entry.status == .expired {
                        expired(entry)
                    } else if entry.status == .offered {
                        offer(entry)
                    } else {
                        EmptyStateView(systemImage: "checkmark.circle", title: "This offer is closed",
                                       message: "You've already answered this offer.",
                                       actionTitle: "Back to My Bookings") { dismiss() }
                    }
                } else {
                    ProgressView()
                }
            }
            .phScreenBackground()
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close", systemImage: "xmark") { dismiss() }
                }
            }
            .navigationDestination(isPresented: $findAnotherTime) {
                if let entry { ChooseSlotView(listingId: entry.activityId) }
            }
        }
        .task(id: entry?.offerExpiresAt) { await waitForExpiry() }
    }

    // MARK: Offer

    private func offer(_ entry: WaitlistEntry) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: PHSpacing.m) {
                    VStack(spacing: PHSpacing.xs) {
                        TagView("Spot available", tone: .success)
                        Text("A spot opened up!")
                            .font(.phTitle1)
                            .foregroundStyle(Color.phInk)
                        Text("Confirm before the timer ends to book it.")
                            .font(.phSubhead)
                            .foregroundStyle(Color.phInk2)
                    }
                    .multilineTextAlignment(.center)

                    countdown(until: entry.offerExpiresAt ?? .now)

                    VStack(spacing: PHSpacing.s) {
                        HStack(spacing: PHSpacing.s) {
                            ListingThumbnail(category: ActivityCategory.from(entry.activityCategory), size: 48)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(entry.activityTitle).font(.phHeadline).foregroundStyle(Color.phInk)
                                Text(entry.providerName).font(.phSubhead).foregroundStyle(Color.phInk2)
                            }
                            Spacer()
                        }
                        Divider()
                        SummaryRow(label: "Date", value: ProviderDateFormat.weekdayDate(entry.startDate))
                        SummaryRow(label: "Time", value: ProviderDateFormat.timeRange(entry.startDate, entry.endDate))
                        SummaryRow(label: "People", value: "\(entry.people)")
                        SummaryRow(label: "Location", value: entry.location)
                        Divider()
                        SummaryRow(label: "Total", value: entry.priceText, emphasised: true)
                    }
                    .phCard()

                    Label("If the timer runs out, the spot passes to the next person on the waitlist.",
                          systemImage: "info.circle")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.m)
            }

            BottomActionBar {
                PHButton("Confirm booking", isLoading: isConfirming) { confirm(entry) }
                    .disabled(isDeclining)
                PHButton("No thanks", kind: .ghost, isLoading: isDeclining) { decline(entry) }
                    .disabled(isConfirming)
            }
        }
        .navigationTitle("Confirm your spot")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Demo helper, like "Simulate scan" in F2: shows Offer expired without waiting 15 minutes.
            ToolbarItem(placement: .topBarTrailing) {
                Menu("More", systemImage: "ellipsis") {
                    Button("Simulate timer running out (demo)", systemImage: "forward.end") {
                        hasExpired = true
                        Task { await store.expire(entry) }
                    }
                }
            }
        }
    }

    private func countdown(until expires: Date) -> some View {
        VStack(spacing: PHSpacing.xxs) {
            Text(timerInterval: Date.now...max(expires, .now), countsDown: true)
                .font(.system(size: 56, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(Color.phBrand)
            Text("left to confirm")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, PHSpacing.l)
        .background(Color.phBrandTint, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Time left to confirm")
    }

    // MARK: Expired

    private func expired(_ entry: WaitlistEntry) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: PHSpacing.m) {
                    Image(systemName: "timer")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(Color.phInk2)
                        .frame(width: 84, height: 84)
                        .background(Color.phSand, in: Circle())
                    Text("This offer has ended")
                        .font(.phTitle1)
                        .foregroundStyle(Color.phInk)
                    Text("The 15 minutes to confirm \(entry.activityTitle) on \(ProviderDateFormat.session(entry.startDate)) have passed, so the spot was offered to the next person on the waitlist.")
                        .font(.phBody)
                        .foregroundStyle(Color.phInk2)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, PHSpacing.l)
                .padding(.top, PHSpacing.xxl)
            }

            BottomActionBar {
                PHButton("Find another time") { findAnotherTime = true }
                PHButton("Back to My Bookings", kind: .secondary) { dismiss() }
            }
        }
        .navigationTitle("Offer expired")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: Actions

    /// Switches to Offer expired the moment the timer reaches zero and passes the spot on.
    private func waitForExpiry() async {
        guard let entry, entry.status == .offered, let expires = entry.offerExpiresAt else { return }
        let remaining = expires.timeIntervalSinceNow
        if remaining > 0 {
            try? await Task.sleep(for: .seconds(remaining))
        }
        guard !Task.isCancelled, store.entry(id: entryId)?.status == .offered else { return }
        hasExpired = true
        await store.expire(entry)
    }

    private func confirm(_ entry: WaitlistEntry) {
        isConfirming = true
        Task {
            defer { isConfirming = false }
            do {
                _ = try await store.accept(entry)
                dismiss()
            } catch WaitlistService.WaitlistError.offerExpired {
                hasExpired = true
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func decline(_ entry: WaitlistEntry) {
        isDeclining = true
        Task {
            defer { isDeclining = false }
            do {
                try await store.decline(entry)
                dismiss()
            } catch {
                errorMessage = "Couldn't release the spot. Try again."
            }
        }
    }
}
