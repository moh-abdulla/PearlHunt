import SwiftUI

/// Activity Detail: photo, tags, rating, place and distance, key facts, description,
/// the provider, and Book now (which hands over to Booking, F4).
struct ActivityDetailView: View {
    let listingId: String

    @Environment(DiscoveryStore.self) private var store
    @Environment(ReviewsStore.self) private var reviewsStore
    @Environment(SessionStore.self) private var session
    @State private var showReport = false

    var body: some View {
        Group {
            if let listing = store.listing(id: listingId) {
                content(listing)
            } else {
                EmptyStateView(systemImage: "safari", title: "Activity not found",
                               message: "It may no longer be available.")
            }
        }
        .phScreenBackground()
        .toolbar(.hidden, for: .tabBar)
        .navigationBarTitleDisplayMode(.inline)
        // Load this activity's reviews (F7) so the rating matches the Reviews screen.
        .task(id: listingId) {
            guard let listing = store.listing(id: listingId).flatMap({ ReviewListing(listing: $0) }),
                  let actor = ReviewActor(user: session.currentUser) else { return }
            await reviewsStore.refresh(listing: listing, actor: actor)
        }
        // Keep the Discover cards in step when a review is written, edited or removed here.
        .onChange(of: liveRatingKey) {
            guard reviewsStore.hasLoaded(listingID: listingId) else { return }
            let summary = reviewsStore.ratingSummary(for: listingId)
            store.updateRating(listingId: listingId, average: summary.average, count: summary.count)
        }
    }

    private var liveRatingKey: String {
        let summary = reviewsStore.ratingSummary(for: listingId)
        return "\(reviewsStore.hasLoaded(listingID: listingId))|\(summary.average ?? 0)|\(summary.count)"
    }

    /// Live F7 rating once the reviews have loaded; the listing's saved rating only if loading failed.
    private func ratingLine(_ listing: Listing) -> String {
        guard reviewsStore.hasLoaded(listingID: listingId) else {
            // Don't flash the listing's saved rating while the live one loads.
            if reviewsStore.storageError == nil { return "Loading reviews…" }
            return listing.ratingWithCountText
        }
        let summary = reviewsStore.ratingSummary(for: listingId)
        guard let average = summary.average else { return "No reviews yet" }
        let count = summary.count == 1 ? "1 review" : "\(summary.count) reviews"
        return "\(average.formatted(.number.precision(.fractionLength(1)))) (\(count))"
    }

    private func content(_ listing: Listing) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    ListingPhotoGallery(category: listing.categoryKind, photoURLs: listing.photoURLs)

                    VStack(alignment: .leading, spacing: PHSpacing.xs) {
                        HStack(spacing: PHSpacing.xs) {
                            TagView(listing.category)
                            if listing.level == .beginner {
                                TagView("Beginner friendly", tone: .info)
                            }
                        }
                        Text(listing.title)
                            .font(.phTitle1)
                            .foregroundStyle(Color.phInk)
                        HStack(spacing: PHSpacing.xs) {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill").foregroundStyle(Color.phStar).imageScale(.small)
                                Text(ratingLine(listing))
                                    .foregroundStyle(Color.phInk2)
                            }
                            NavigationLink("See reviews", value: DiscoveryRoute.reviews(listingId))
                                .foregroundStyle(Color.phBrand)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .font(.phSubhead)

                        HStack {
                            Label(locationLine(listing), systemImage: "mappin.and.ellipse")
                                .foregroundStyle(Color.phInk2)
                            Spacer()
                            NavigationLink("Directions", value: DiscoveryRoute.directions(listingId))
                                .foregroundStyle(Color.phBrand)
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .font(.phSubhead)
                    }

                    HStack(spacing: PHSpacing.s) {
                        FactTile(systemImage: "clock", value: listing.durationText, label: "Duration")
                        FactTile(systemImage: "waveform.path.ecg", value: listing.level.rawValue, label: "Level")
                        FactTile(systemImage: "person.2", value: "Max \(listing.maxGroupSize)", label: "Group size")
                    }

                    Text(listing.description)
                        .font(.phBody)
                        .foregroundStyle(Color.phInk2)

                    NextSessionsSection(listingId: listing.id ?? "")

                    ProviderSummaryCard(listing: listing)

                    NavigationLink(value: DiscoveryRoute.messages) {
                        Text("Share to chat")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .secondary))
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            }

            BottomActionBar {
                HStack(spacing: PHSpacing.m) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(listing.priceText)
                            .font(.phTitle2)
                            .foregroundStyle(Color.phInk)
                        Text("per person")
                            .font(.phCaption)
                            .foregroundStyle(Color.phInk2)
                    }
                    NavigationLink(value: DiscoveryRoute.booking(listingId)) {
                        Text("Book now")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .primary))
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { showReport = true } label: { Image(systemName: "flag") }
                    .accessibilityLabel("Report listing")
                ShareLink(item: "\(listing.title) on PearlHunt — \(listing.priceText) per person at \(listing.locationName)") {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share")
                Button {
                    Task { await store.toggleSaved(listing) }
                } label: {
                    Image(systemName: store.isSaved(listing) ? "heart.fill" : "heart")
                        .foregroundStyle(store.isSaved(listing) ? Color.phBrand : Color.phInk)
                }
                .accessibilityLabel(store.isSaved(listing) ? "Remove from saved" : "Save activity")
            }
        }
        .sheet(isPresented: $showReport) {
            ReportListingSheet(listing: listing)
        }
    }

    private func locationLine(_ listing: Listing) -> String {
        guard let distance = store.distance(to: listing) else { return listing.locationName }
        return "\(listing.locationName) • \(distanceText(distance)) away"
    }
}

/// A small outlined tile with an icon, value and label (Duration, Level, Group size).
struct FactTile: View {
    let systemImage: String
    let value: String
    let label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: systemImage)
                .foregroundStyle(Color.phBrand)
            Text(value)
                .font(.phHeadline)
                .foregroundStyle(Color.phInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard(padding: PHSpacing.s)
        .accessibilityElement(children: .combine)
    }
}

/// The provider row on Activity Detail with a View button.
struct ProviderSummaryCard: View {
    let listing: Listing

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            ProviderAvatar(name: listing.providerName, size: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(listing.providerName)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Label("Verified provider", systemImage: "checkmark.circle")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phSuccess)
            }
            Spacer()
            NavigationLink(value: DiscoveryRoute.provider(listing.providerId)) {
                Text("View")
                    .font(.phCallout)
                    .foregroundStyle(Color.phInk)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous).strokeBorder(Color.phInk, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("View \(listing.providerName)")
        }
        .phCard(padding: PHSpacing.s)
    }
}

/// A teal circle with the provider's initials, e.g. "CS".
struct ProviderAvatar: View {
    let name: String
    var size: CGFloat = 48

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased()
    }

    var body: some View {
        Text(initials)
            .font(.system(size: size * 0.36, weight: .bold, design: .rounded))
            .foregroundStyle(Color.phTeal)
            .frame(width: size, height: size)
            .background(Color.phTealTint, in: Circle())
            .accessibilityHidden(true)
    }
}

/// Report a listing: pick a reason and it goes to the moderation queue (F7 / F10).
struct ReportListingSheet: View {
    let listing: Listing

    @Environment(DiscoveryStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var reason: String?
    @State private var isSending = false
    @State private var isSent = false
    @State private var errorMessage: String?

    private let reasons = ["Wrong or misleading details", "Safety concern", "Inappropriate content",
                           "Scam or fraud", "Something else"]

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            if isSent {
                VStack(spacing: PHSpacing.s) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(Color.phSuccess)
                        .frame(width: 72, height: 72)
                        .background(Color.phSuccessTint, in: Circle())
                    Text("Thanks for telling us")
                        .font(.phTitle2)
                        .foregroundStyle(Color.phInk)
                    Text("Our team will review “\(listing.title)”.")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                        .multilineTextAlignment(.center)
                    PHButton("Done") { dismiss() }
                }
                .frame(maxWidth: .infinity)
            } else {
                Text("Report this listing")
                    .font(.phTitle2)
                    .foregroundStyle(Color.phInk)
                Text("Choose what's wrong. Reports are private.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                VStack(spacing: PHSpacing.xs) {
                    ForEach(reasons, id: \.self) { option in
                        Button {
                            reason = option
                        } label: {
                            HStack {
                                Image(systemName: reason == option ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(reason == option ? Color.phBrand : Color.phInk3)
                                Text(option)
                                    .font(.phBody)
                                    .foregroundStyle(Color.phInk)
                                Spacer()
                            }
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(reason == option ? .isSelected : [])
                    }
                }
                if let errorMessage {
                    MessageBanner(text: errorMessage)
                }
                PHButton("Send report", isLoading: isSending) {
                    Task { await send() }
                }
                .disabled(reason == nil)
            }
        }
        .padding(PHSpacing.l)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phSurface)
    }

    private func send() async {
        guard let reason else { return }
        isSending = true
        defer { isSending = false }
        do {
            try await store.report(listing, reason: reason)
            withAnimation(.snappy) { isSent = true }
        } catch {
            errorMessage = "Couldn't send the report. \(error.localizedDescription)"
        }
    }
}

/// "Next sessions": the activity's next few dates and times with spots left, so explorers see
/// when it runs before tapping Book now. "See all dates" opens the booking calendar (F3).
struct NextSessionsSection: View {
    let listingId: String
    @Environment(DiscoveryStore.self) private var store

    var body: some View {
        let sessions = Array(store.upcomingSlots(for: listingId).sorted { $0.startDate < $1.startDate }.prefix(4))

        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            Text("Next sessions").font(.phHeadline).foregroundStyle(Color.phInk)

            if sessions.isEmpty {
                Text("No upcoming sessions yet. Save it to hear when new dates are added.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
            } else {
                VStack(spacing: 0) {
                    ForEach(sessions) { slot in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(ProviderDateFormat.weekdayDate(slot.startDate))
                                    .font(.phBody)
                                    .foregroundStyle(Color.phInk)
                                Text(ProviderDateFormat.timeRange(slot.startDate, slot.endDate))
                                    .font(.phFootnote)
                                    .foregroundStyle(Color.phInk2)
                            }
                            Spacer()
                            Text(slot.isFull ? "Full · waitlist" : (slot.spotsLeft == 1 ? "1 spot left" : "\(slot.spotsLeft) spots left"))
                                .font(.phFootnote)
                                .foregroundStyle(slot.isFull ? Color.phWarning : Color.phSuccess)
                        }
                        .padding(.vertical, PHSpacing.xs)
                        .accessibilityElement(children: .combine)
                        if slot.id != sessions.last?.id { Divider().overlay(Color.phLine) }
                    }
                }
                NavigationLink(value: DiscoveryRoute.booking(listingId)) {
                    Text("See all dates")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phBrand)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
        }
        .padding(PHSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
    }
}
