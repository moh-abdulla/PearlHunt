import SwiftUI
import MapKit

/// A group of nearby activities shown as one numbered pin until the explorer zooms in.
struct ActivityCluster: Identifiable {
    let listings: [Listing]
    let coordinate: CLLocationCoordinate2D

    var id: String { listings.compactMap(\.id).joined(separator: "|") }
    var single: Listing? { listings.count == 1 ? listings.first : nil }

    /// Groups listings that fall in the same grid cell for the visible map area. The cell size
    /// follows the zoom level, so clusters split apart as the explorer zooms in.
    static func make(from listings: [Listing], in region: MKCoordinateRegion) -> [ActivityCluster] {
        let cell = max(region.span.latitudeDelta / 7, 0.0005)
        let groups = Dictionary(grouping: listings) { listing in
            "\(Int(floor(listing.latitude / cell)))_\(Int(floor(listing.longitude / cell)))"
        }
        return groups.values.map { members in
            let latitude = members.map(\.latitude).reduce(0, +) / Double(members.count)
            let longitude = members.map(\.longitude).reduce(0, +) / Double(members.count)
            return ActivityCluster(listings: members, coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
        }
        .sorted { $0.id < $1.id }
    }

    /// A map region that fits every activity in the cluster.
    var region: MKCoordinateRegion {
        let latitudes = listings.map(\.latitude)
        let longitudes = listings.map(\.longitude)
        let span = MKCoordinateSpan(
            latitudeDelta: max((latitudes.max()! - latitudes.min()!) * 1.8, 0.01),
            longitudeDelta: max((longitudes.max()! - longitudes.min()!) * 1.8, 0.01)
        )
        return MKCoordinateRegion(center: coordinate, span: span)
    }
}

extension MKCoordinateRegion {
    /// Most of Bahrain's main island, the Map's starting view.
    static let bahrainOverview = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 26.2000, longitude: 50.5700),
        span: MKCoordinateSpan(latitudeDelta: 0.16, longitudeDelta: 0.16)
    )

    static func around(_ coordinate: CLLocationCoordinate2D, span: Double = 0.06) -> MKCoordinateRegion {
        MKCoordinateRegion(center: coordinate, span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
    }

    func contains(_ coordinate: CLLocationCoordinate2D) -> Bool {
        abs(coordinate.latitude - center.latitude) <= span.latitudeDelta / 2
            && abs(coordinate.longitude - center.longitude) <= span.longitudeDelta / 2
    }
}

/// The red map pin with the activity's category icon. The selected pin is larger.
struct ActivityMapPin: View {
    let category: ActivityCategory
    var isSelected = false

    var body: some View {
        let size: CGFloat = isSelected ? 46 : 36
        VStack(spacing: -size * 0.18) {
            Circle()
                .fill(Color(hex: 0xC8102E))
                .frame(width: size, height: size)
                .overlay {
                    Circle()
                        .fill(.white)
                        .padding(size * 0.16)
                        .overlay {
                            Image(systemName: category.symbol)
                                .font(.system(size: size * 0.32, weight: .bold))
                                .foregroundStyle(Color(hex: 0xC8102E))
                        }
                }
                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            Triangle()
                .fill(Color(hex: 0xC8102E))
                .frame(width: size * 0.42, height: size * 0.36)
        }
        .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
        // The drawn pin is 36 pt; the tap area is at least 44.
        .frame(minWidth: 44, minHeight: 44)
        .contentShape(Rectangle())
        .animation(.spring(duration: 0.25), value: isSelected)
    }
}

/// A numbered red bubble for a cluster of activities.
struct ClusterBubble: View {
    let count: Int

    var body: some View {
        Text("\(count)")
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 44, height: 44)
            .background(Color(hex: 0xC8102E), in: Circle())
            .overlay(Circle().strokeBorder(.white, lineWidth: 2.5))
            .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
            .accessibilityLabel("\(count) activities here. Tap to zoom in.")
    }
}

/// The blue dot for the explorer's manual location (GPS uses the system's own dot).
struct ManualLocationDot: View {
    var body: some View {
        ZStack {
            Circle().fill(Color.blue.opacity(0.18)).frame(width: 48, height: 48)
            Circle().fill(.white).frame(width: 18, height: 18)
            Circle().fill(Color.blue).frame(width: 13, height: 13)
        }
        .accessibilityLabel("Your location")
    }
}

struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            path.closeSubpath()
        }
    }
}

/// The small card at the bottom of the map for the tapped pin.
struct PinMiniCard: View {
    let listing: Listing
    let distance: Double?

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            ListingThumbnail(category: listing.categoryKind, photoURL: listing.photoURLs.first, size: 64)
            VStack(alignment: .leading, spacing: 3) {
                Text(listing.title)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                if let distance {
                    Label("\(distanceText(distance)) away", systemImage: "location")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                } else {
                    Label(listing.area, systemImage: "mappin.and.ellipse")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                PriceRatingLine(listing: listing)
            }
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color.phInk3)
        }
        .padding(PHSpacing.s)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 14, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the activity")
    }
}

/// The search field floating over the map.
struct MapSearchField: View {
    @Binding var text: String
    let onSubmit: () -> Void
    let onClear: () -> Void
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: PHSpacing.xs) {
            Image(systemName: "magnifyingglass").foregroundStyle(Color.phInk2)
            TextField("Search an area…", text: $text)
                .font(.phBody)
                .focused($isFocused)
                .foregroundStyle(Color.phInk)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit(onSubmit)
            if !text.isEmpty {
                Button(action: onClear) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.phInk2)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Clear area")
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
        // Tapping anywhere on the pill starts typing, not only on the text line.
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
    }
}
