import SwiftUI

/// "Featured today" on Discover: a large photo card for one of the best-rated activities.
struct FeaturedActivityCard: View {
    let listing: Listing

    var body: some View {
        ListingBannerArea(listing: listing, height: 230)
            .overlay {
                // Darken the bottom of the photo so the white text stays readable.
                LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
            }
            .overlay(alignment: .topLeading) {
                Label("Featured today", systemImage: "sparkles")
                    .font(.phCaption)
                    // Fixed dark text: the pill stays white in dark mode too, so phInk (light there) would vanish.
                    .foregroundStyle(Color(hex: 0x1E1A18))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white, in: Capsule())
                    .padding(PHSpacing.s)
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(listing.title)
                        .font(.phTitle2)
                        .lineLimit(2)
                    HStack(spacing: PHSpacing.xs) {
                        Label(listing.ratingWithCountText, systemImage: "star.fill")
                        Text("•")
                        Text(listing.area)
                        Text("•")
                        Text(listing.priceText)
                    }
                    .font(.phFootnote)
                    .lineLimit(1)
                }
                .foregroundStyle(.white)
                .padding(PHSpacing.m)
            }
            .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Featured today: \(listing.title), \(listing.ratingWithCountText), \(listing.area), \(listing.priceText)")
    }
}

/// A titled horizontal row of small photo cards, e.g. "Near you" or "This weekend".
struct ActivityCarousel: View {
    struct Item: Identifiable {
        let listing: Listing
        /// The second line under the title, e.g. "2.4 km away" or "Fri 14:00".
        let detail: String
        var id: String { listing.id ?? listing.title }
    }

    let title: String
    let systemImage: String
    let items: [Item]

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            Label(title, systemImage: systemImage)
                .font(.phHeadline)
                .foregroundStyle(Color.phInk)
                .padding(.horizontal, PHSpacing.l)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PHSpacing.s) {
                    ForEach(items) { item in
                        NavigationLink(value: DiscoveryRoute.detail(item.listing.id ?? "")) {
                            SmallActivityCard(listing: item.listing, detail: item.detail)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
            }
        }
    }
}

/// One card in an `ActivityCarousel`: photo, title, price and a short detail line.
struct SmallActivityCard: View {
    let listing: Listing
    let detail: String
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// A little bigger on iPad, where the text is larger too.
    private var isWide: Bool { sizeClass == .regular }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ListingBannerArea(listing: listing, height: isWide ? 130 : 100)
            VStack(alignment: .leading, spacing: 2) {
                Text(listing.title)
                    .font(.phSubhead.weight(.semibold))
                    .foregroundStyle(Color.phInk)
                    .lineLimit(2, reservesSpace: true)
                Text(detail)
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)
                    .lineLimit(1)
                Text(listing.priceText)
                    .font(.phCaption.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
            }
            .padding(PHSpacing.s)
        }
        .frame(width: isWide ? 210 : 160)
        .background(Color.phSurface)
        .clipShape(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
        .accessibilityElement(children: .combine)
    }
}
