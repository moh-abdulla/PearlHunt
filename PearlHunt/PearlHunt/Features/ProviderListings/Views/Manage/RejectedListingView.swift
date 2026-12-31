import SwiftUI

/// A rejected listing: the admin's note, the items to fix, and Resubmit for review.
/// Tapping an item that still needs fixing opens Edit listing; saving ticks it off.
struct RejectedListingView: View {
    let listingId: String

    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let listing = store.listing(id: listingId) {
                content(listing)
            } else {
                EmptyStateView(systemImage: "square.grid.2x2", title: "Listing not found", message: "")
            }
        }
        .phScreenBackground()
        .navigationTitle(store.listing(id: listingId)?.title ?? "Listing")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            if let status = store.listing(id: listingId)?.status {
                ToolbarItem(placement: .topBarTrailing) {
                    ListingStatusTag(status: status)
                        .fixedSize()
                }
                .sharedBackgroundVisibility(.hidden)
            }
        }
    }

    private func content(_ listing: Listing) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    adminNote(listing)

                    if let items = listing.fixItems, !items.isEmpty {
                        Text("Fix these items")
                            .font(.phHeadline)
                            .foregroundStyle(Color.phInk)

                        VStack(spacing: 0) {
                            ForEach(items) { item in
                                fixRow(item)
                                if item.id != items.last?.id {
                                    Divider().overlay(Color.phLine).padding(.leading, 56)
                                }
                            }
                        }
                        .phCard(padding: PHSpacing.xxs)
                    }

                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
            }

            BottomActionBar {
                // Only once every item the admin asked for is done, so it isn't sent back unchanged.
                let openItems = (listing.fixItems ?? []).filter { !$0.isDone }.count
                if listing.status == .rejected && openItems > 0 {
                    Text(openItems == 1 ? "Fix 1 more item to resubmit." : "Fix \(openItems) more items to resubmit.")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity)
                }
                PHButton(listing.status == .pending ? "Sent for review" : "Resubmit for review", isLoading: isSubmitting) {
                    Task { await resubmit(listing) }
                }
                .disabled(listing.status != .rejected || openItems > 0)

                NavigationLink(value: ProviderRoute.editListing(listingId, fixItemId: nil)) {
                    Text("Edit listing")
                        .font(.phButton)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(PHButtonStyle(kind: .secondary))
            }
        }
    }

    private func adminNote(_ listing: Listing) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            Label("Not approved — fix and resubmit", systemImage: "exclamationmark.triangle")
                .font(.phHeadline)
                .foregroundStyle(Color.phBrand)
            if let note = listing.adminNote {
                Text("Admin note: “\(note)”")
                    .font(.system(.subheadline, design: .rounded, weight: .semibold))
                    .foregroundStyle(Color.phInk)
            }
            Text("Reviewed by PearlHunt Admin • \(ProviderDateFormat.shortDate(listing.reviewedAt ?? listing.submittedAt))")
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
        .padding(PHSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.phBrandTint, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
    }

    @ViewBuilder
    private func fixRow(_ item: ListingFixItem) -> some View {
        let row = HStack(spacing: PHSpacing.s) {
            Image(systemName: item.isDone ? "checkmark.circle" : icon(for: item.kind))
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(item.isDone ? Color.phSuccess : Color.phBrand)
                .frame(width: 36, height: 36)
                .background(item.isDone ? Color.phSuccessTint : Color.phBrandTint, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.phBody)
                    .foregroundStyle(Color.phInk)
                Text(item.detail)
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }
            Spacer()
            if !item.isDone {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.phInk2)
            }
        }
        .padding(PHSpacing.s)
        .contentShape(Rectangle())

        if item.isDone {
            row.accessibilityElement(children: .combine).accessibilityValue("Done")
        } else {
            NavigationLink(value: ProviderRoute.editListing(listingId, fixItemId: item.id)) { row }
                .buttonStyle(.plain)
        }
    }

    private func icon(for kind: ListingFixItem.Kind) -> String {
        switch kind {
        case .safety: "shield"
        case .photo: "photo"
        case .details: "list.bullet"
        }
    }

    private func resubmit(_ listing: Listing) async {
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            try await store.resubmit(listing)
            dismiss()
        } catch {
            errorMessage = "Couldn't resubmit the listing. \(error.localizedDescription)"
        }
    }
}
