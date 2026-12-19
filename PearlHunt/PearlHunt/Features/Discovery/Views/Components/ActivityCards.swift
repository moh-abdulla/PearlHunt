import SwiftUI

/// A list row for an activity: thumbnail, title, place, price and rating, with a chevron.
/// Used by category lists, search results, the provider profile and Saved.
struct ActivityRow: View {
    let listing: Listing
    var distance: Double? = nil
    var highlight: String? = nil
    var showsChevron = true
    var trailing: AnyView? = nil

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            ListingThumbnail(category: listing.categoryKind, photoURL: listing.photoURLs.first, size: 72)

            VStack(alignment: .leading, spacing: 4) {
                HighlightedText(text: listing.title, highlight: highlight)
                    .font(.phHeadline)
                    .lineLimit(2)
                Label {
                    Text(distance.map { "\(listing.area) • \(distanceText($0))" } ?? listing.area)
                } icon: {
                    Image(systemName: "mappin.and.ellipse")
                }
                .font(.phFootnote)
                .foregroundStyle(Color.phInk2)
                PriceRatingLine(listing: listing)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let trailing {
                trailing
            } else if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.phInk3)
            }
        }
        .phCard(padding: PHSpacing.s)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// "BHD 15  ★ 4.7"
struct PriceRatingLine: View {
    let listing: Listing
    var showsReviewCount = false

    var body: some View {
        HStack(spacing: PHSpacing.xs) {
            Text(listing.priceText)
                .foregroundStyle(Color.phBrand)
            HStack(spacing: 3) {
                Image(systemName: "star.fill")
                    .foregroundStyle(Color.phStar)
                    .imageScale(.small)
                Text(showsReviewCount ? listing.ratingWithCountText : listing.ratingText)
                    .foregroundStyle(Color.phInk)
            }
        }
        .font(.system(.footnote, design: .rounded, weight: .medium))
    }
}

/// The title with the searched letters in pearl red, e.g. "**Pot**tery for Beginners".
struct HighlightedText: View {
    let text: String
    let highlight: String?

    var body: some View {
        Text(attributed)
    }

    private var attributed: AttributedString {
        var string = AttributedString(text)
        string.foregroundColor = Color.phInk
        guard let highlight, !highlight.isEmpty,
              let range = string.range(of: highlight, options: [.caseInsensitive, .diacriticInsensitive]) else { return string }
        string[range].foregroundColor = Color.phBrand
        return string
    }
}

/// The large "Popular this week" card with a photo area, Popular tag and heart.
struct PopularActivityCard: View {
    let listing: Listing
    let isSaved: Bool
    /// People booked into this activity's sessions in the next seven days (from Booking, F3).
    var bookedThisWeek = 0
    let onToggleSaved: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ListingBannerArea(listing: listing, height: 150)
                .overlay(alignment: .topLeading) {
                    Text("Popular")
                        .font(.phCaption)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color(hex: 0x1E1A18), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .padding(PHSpacing.s)
                }
                .overlay(alignment: .topTrailing) {
                    HeartButton(isSaved: isSaved, action: onToggleSaved)
                        .padding(PHSpacing.s)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(listing.title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Label(listing.locationName, systemImage: "mappin.and.ellipse")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                if bookedThisWeek > 0 {
                    Label(bookedThisWeek == 1 ? "1 person booked this week" : "\(bookedThisWeek) people booked this week",
                          systemImage: "flame")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
                HStack {
                    Text(listing.priceText)
                        .font(.phHeadline)
                        .foregroundStyle(Color.phBrand)
                    Spacer()
                    HStack(spacing: 3) {
                        Image(systemName: "star.fill").foregroundStyle(Color.phStar).imageScale(.small)
                        Text(listing.ratingWithCountText).foregroundStyle(Color.phInk2)
                    }
                    .font(.phFootnote)
                }
            }
            .padding(PHSpacing.m)
        }
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
        .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
    }
}

/// The gradient (or photo) area at the top of a card, without rounded corners of its own.
struct ListingBannerArea: View {
    let listing: Listing
    let height: CGFloat

    var body: some View {
        Rectangle()
            .fill(CategoryGradient(category: listing.categoryKind))
            .frame(height: height)
            .overlay {
                if let photo = listing.photoURLs.first, let url = URL(string: photo) {
                    AsyncImage(url: url) { $0.resizable().scaledToFill() } placeholder: {
                        CategoryIcon(category: listing.categoryKind, size: height * 0.62)
                    }
                } else {
                    CategoryIcon(category: listing.categoryKind, size: height * 0.62)
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// The round white heart button used on cards and the detail screen.
struct HeartButton: View {
    let isSaved: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: isSaved ? "heart.fill" : "heart")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(isSaved ? Color.phBrand : Color.phInk)
                .frame(width: 44, height: 44)
                .background(Color.phSurface, in: Circle())
                .overlay(Circle().strokeBorder(Color.phLine))
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSaved)
        .accessibilityLabel(isSaved ? "Remove from saved" : "Save activity")
    }
}

/// A round outlined icon button, e.g. search or share in a header.
struct CircleIconButton: View {
    let systemImage: String
    let label: String
    var showsBadge = false

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(Color.phInk)
            .frame(width: 44, height: 44)
            .background(Color.phSurface, in: Circle())
            .overlay(Circle().strokeBorder(Color.phLine))
            .overlay(alignment: .topTrailing) {
                if showsBadge {
                    Circle().fill(Color.phBrand).frame(width: 9, height: 9).offset(x: -8, y: 8)
                }
            }
            .accessibilityLabel(label)
    }
}

/// A horizontally scrolling row of category chips with "All" first.
struct CategoryChipRow: View {
    let categories: [DiscoverCategory]
    let selected: DiscoverCategory?
    let onSelect: (DiscoverCategory?) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: PHSpacing.xs) {
                    ChipView("All", isSelected: selected == nil) { onSelect(nil) }
                        .id("all")
                    ForEach(categories) { category in
                        ChipView(category.rawValue, isSelected: selected == category) { onSelect(category) }
                            .id(category.id)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
            }
            .scrollClipDisabled()
            // Keep the selected chip in view, e.g. "Outdoors" at the far end.
            .onAppear { proxy.scrollTo(selected?.id ?? "all", anchor: .center) }
            .onChange(of: selected) {
                withAnimation(.snappy) { proxy.scrollTo(selected?.id ?? "all", anchor: .center) }
            }
        }
    }
}
