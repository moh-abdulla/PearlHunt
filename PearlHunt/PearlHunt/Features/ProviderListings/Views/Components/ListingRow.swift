import SwiftUI

/// One listing card on the Provider Dashboard, with its status tag.
/// Rejected listings also show the admin's reason in red under the title.
struct ListingRow: View {
    let listing: Listing

    var body: some View {
        HStack(alignment: .top, spacing: PHSpacing.s) {
            ListingThumbnail(category: listing.categoryKind, photoURL: listing.photoURLs.first)

            VStack(alignment: .leading, spacing: 3) {
                HStack(alignment: .top) {
                    Text(listing.title)
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    ListingStatusTag(status: listing.status)
                }

                Text(subtitle)
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)

                if listing.status == .rejected, let note = listing.adminNote {
                    Text("Admin: \(note)")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phBrand)
                        .lineLimit(2)
                }
            }
        }
        .phCard(padding: PHSpacing.s)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        switch listing.status {
        case .approved:
            "\(listing.bookingCount) bookings • ★ \(listing.ratingText)"
        case .pending:
            "Sent \(ProviderDateFormat.shortDate(listing.submittedAt))"
        case .rejected:
            "Reviewed \(ProviderDateFormat.shortDate(listing.reviewedAt ?? listing.submittedAt))"
        case .archived:
            "Archived"
        }
    }
}

/// The colored status label for a listing.
struct ListingStatusTag: View {
    let status: ListingStatus

    var body: some View {
        TagView(status.label, tone: tone)
    }

    private var tone: TagView.Tone {
        switch status {
        case .approved: .success
        case .pending: .pending
        case .rejected: .danger
        case .archived: .neutral
        }
    }
}

/// A white counter card, e.g. "4 listings" or "18 bookings this week".
struct StatTile: View {
    let value: String
    let label: String
    var highlighted = false

    var body: some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.phTitle1)
                .foregroundStyle(highlighted ? Color.phBrand : Color.phInk)
                .contentTransition(.numericText())
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity)
        .phCard(padding: PHSpacing.s)
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    let sample = ProviderSampleData.make(providerId: "p", providerName: "Clay Studio Bahrain")
    VStack(spacing: 12) {
        HStack { StatTile(value: "4", label: "listings"); StatTile(value: "18", label: "bookings this week", highlighted: true) }
        ForEach(sample.listings) { ListingRow(listing: $0) }
    }
    .padding()
    .phScreenBackground()
}
