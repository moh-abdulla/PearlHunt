import SwiftUI

/// The square listing image: the first uploaded photo, or a soft category gradient with an icon
/// (the style used for listing cards in the Figma).
struct ListingThumbnail: View {
    let category: ActivityCategory
    var photoURL: String? = nil
    var size: CGFloat = 56

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
            .fill(CategoryGradient(category: category))
            .frame(width: size, height: size)
            .overlay {
                if let photoURL {
                    ListingPhoto(photoURL: photoURL) {
                        CategoryIcon(category: category, size: size)
                    }
                    .frame(width: size, height: size)
                    .clipShape(RoundedRectangle(cornerRadius: size * 0.2, style: .continuous))
                } else {
                    CategoryIcon(category: category, size: size)
                }
            }
            .accessibilityHidden(true)
    }
}

/// A wide header image for a listing (Manage listing, Edit listing).
struct ListingBanner: View {
    let category: ActivityCategory
    var photoURL: String? = nil
    /// Leave nil for the standard size: taller on iPad so the photo isn't a thin strip.
    var height: CGFloat? = nil
    @Environment(\.horizontalSizeClass) private var sizeClass

    private var bannerHeight: CGFloat { height ?? (sizeClass == .regular ? 320 : 170) }

    var body: some View {
        let height = bannerHeight
        RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous)
            .fill(CategoryGradient(category: category))
            .frame(height: height)
            .overlay {
                if let photoURL {
                    ListingPhoto(photoURL: photoURL) {
                        CategoryIcon(category: category, size: height * 0.58)
                    }
                } else {
                    CategoryIcon(category: category, size: height * 0.58)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// All of a listing's photos as a swipeable banner with page dots (Activity Detail, Manage listing).
/// With one photo or none it's the plain `ListingBanner`.
struct ListingPhotoGallery: View {
    let category: ActivityCategory
    let photoURLs: [String]
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var page = 0

    private var height: CGFloat { sizeClass == .regular ? 320 : 170 }

    var body: some View {
        if photoURLs.count <= 1 {
            ListingBanner(category: category, photoURL: photoURLs.first)
        } else {
            TabView(selection: $page) {
                ForEach(Array(photoURLs.enumerated()), id: \.offset) { index, url in
                    Rectangle()
                        .fill(CategoryGradient(category: category))
                        .overlay {
                            ListingPhoto(photoURL: url) {
                                CategoryIcon(category: category, size: height * 0.58)
                            }
                        }
                        .clipped()
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Text("\(page + 1) / \(photoURLs.count)")
                    .font(.phCaption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, PHSpacing.xs)
                    .padding(.vertical, PHSpacing.xxs)
                    .background(.black.opacity(0.45), in: Capsule())
                    .padding(PHSpacing.s)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Photo \(page + 1) of \(photoURLs.count)")
            .accessibilityHint("Swipe left or right for more photos")
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: page = min(page + 1, photoURLs.count - 1)
                case .decrement: page = max(page - 1, 0)
                @unknown default: break
                }
            }
        }
    }
}

/// A listing photo that fills its frame. Uploaded photos are web URLs (Cloudinary); the sample
/// catalog's photos ship inside the app as "asset:<image name>", so Discover works offline too.
struct ListingPhoto<Placeholder: View>: View {
    static var assetPrefix: String { "asset:" }

    let photoURL: String
    @ViewBuilder let placeholder: () -> Placeholder

    var body: some View {
        if photoURL.hasPrefix(Self.assetPrefix) {
            Image(String(photoURL.dropFirst(Self.assetPrefix.count)))
                .resizable()
                .scaledToFill()
        } else if let url = URL(string: photoURL) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                placeholder()
            }
        } else {
            placeholder()
        }
    }
}

/// The gradient fill for a category.
struct CategoryGradient: ShapeStyle {
    let category: ActivityCategory

    func resolve(in environment: EnvironmentValues) -> LinearGradient {
        let palette = category.palette
        return LinearGradient(colors: [Color(hex: palette.top), Color(hex: palette.bottom)],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// The light circle with the category symbol in the middle of a thumbnail.
struct CategoryIcon: View {
    let category: ActivityCategory
    let size: CGFloat

    var body: some View {
        Circle()
            .fill(.white.opacity(0.4))
            .frame(width: size * 0.56, height: size * 0.56)
            .overlay {
                Image(systemName: category.symbol)
                    .font(.system(size: size * 0.24, weight: .semibold))
                    .foregroundStyle(Color(hex: category.palette.ink))
            }
    }
}

#Preview {
    VStack(spacing: 16) {
        HStack {
            ForEach(ActivityCategory.allCases.prefix(5)) { ListingThumbnail(category: $0) }
        }
        ListingBanner(category: .pottery)
    }
    .padding()
    .phScreenBackground()
}
