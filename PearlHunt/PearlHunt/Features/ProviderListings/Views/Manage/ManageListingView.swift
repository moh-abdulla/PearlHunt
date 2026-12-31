import SwiftUI

/// Manage listing: the listing's photo, status and stats, with Edit and Archive.
/// Archiving asks for confirmation first; existing bookings stay active.
struct ManageListingView: View {
    let listingId: String

    @Environment(ProviderStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showArchiveDialog = false
    @State private var isArchiving = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let listing = store.listing(id: listingId) {
                content(listing)
            } else {
                EmptyStateView(systemImage: "square.grid.2x2", title: "Listing not found",
                               message: "It may have been archived.")
            }
        }
        .phScreenBackground()
        .navigationTitle("Manage listing")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
    }

    private func content(_ listing: Listing) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                ListingPhotoGallery(category: listing.categoryKind, photoURLs: listing.photoURLs)

                VStack(alignment: .leading, spacing: PHSpacing.xxs) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(listing.title)
                            .font(.phTitle2)
                            .foregroundStyle(Color.phInk)
                        Spacer()
                        ListingStatusTag(status: listing.status)
                    }
                    Label(statusLine(listing), systemImage: listing.status == .approved ? "eye" : "clock")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                }

                HStack(spacing: PHSpacing.s) {
                    StatTile(value: "\(listing.bookingCount)", label: "bookings")
                    StatTile(value: listing.reviewCount > 0 ? listing.ratingText : "–", label: "rating", highlighted: true)
                    StatTile(value: "\(listing.reviewCount)", label: listing.reviewCount == 1 ? "review" : "reviews")
                }

                if listing.status == .approved {
                    // F7: read what explorers wrote and reply, in the Reviews tab.
                    Button {
                        store.openReviews(for: listing)
                    } label: {
                        Label("See reviews & reply", systemImage: "star.bubble")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .secondary))
                }

                if let errorMessage {
                    MessageBanner(text: errorMessage)
                }

                VStack(spacing: PHSpacing.s) {
                    NavigationLink(value: ProviderRoute.editListing(listingId, fixItemId: nil)) {
                        Text("Edit listing")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .secondary))

                    NavigationLink(value: ProviderRoute.listingSlots(listingId)) {
                        Text("Manage dates & slots")
                            .font(.phButton)
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .secondary))

                    Button {
                        showArchiveDialog = true
                    } label: {
                        Text("Archive listing")
                            .font(.phButton)
                            .foregroundStyle(Color.phInk)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(Color.phSand, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.bottom, PHSpacing.xl)
        }
        .phDialog(isPresented: $showArchiveDialog) {
            PHDialogCard(systemImage: "eye", title: "Archive this listing?",
                         message: "It will be hidden from Explorers. Existing bookings stay active.") {
                VStack(spacing: PHSpacing.s) {
                    PHButton("Archive", isLoading: isArchiving) {
                        Task { await archive(listing) }
                    }
                    PHButton("Cancel", kind: .secondary) { dismissDialog($showArchiveDialog) }
                }
            }
        }
    }

    private func statusLine(_ listing: Listing) -> String {
        switch listing.status {
        case .approved: "Live • visible to Explorers"
        case .pending: "Waiting for an admin to review"
        case .rejected: "Not visible until it's approved"
        case .archived: "Archived • hidden from Explorers"
        }
    }

    private func archive(_ listing: Listing) async {
        isArchiving = true
        defer { isArchiving = false }
        do {
            try await store.archive(listing)
            dismissDialog($showArchiveDialog)
            dismiss()
        } catch {
            dismissDialog($showArchiveDialog)
            errorMessage = "Couldn't archive the listing. \(error.localizedDescription)"
        }
    }
}
