import SwiftUI
import MapKit

/// A group of nearby activities shown as one numbered pin until the explorer zooms in.
struct ActivityCluster: Identifiable {
    let listings: [Listing]
    let coordinate: CLLocationCoordinate2D

    var id: String { listings.compactMap(\.id).joined(separator: "|") }
    var single: Listing? { listings.count == 1 ? listings.first : nil }

    /// Groups listings that would sit on top of each other at the current zoom: anything closer
    /// than about a pin's width (1/8 of the visible span) joins the same cluster, and clusters that
    /// end up that close are merged too, so two bubbles never overlap. (A fixed grid split
    /// neighbours on either side of a grid line into two overlapping bubbles.)
    static func make(from listings: [Listing], in region: MKCoordinateRegion) -> [ActivityCluster] {
        let threshold = max(region.span.latitudeDelta / 8, 0.0005)
        var groups: [[Listing]] = []
        var centres: [CLLocationCoordinate2D] = []

        func centre(of members: [Listing]) -> CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: members.map(\.latitude).reduce(0, +) / Double(members.count),
                                   longitude: members.map(\.longitude).reduce(0, +) / Double(members.count))
        }
        func isNear(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Bool {
            abs(a.latitude - b.latitude) < threshold && abs(a.longitude - b.longitude) < threshold
        }

        // Sorted first so the same listings always cluster the same way.
        for listing in listings.sorted(by: { ($0.id ?? "") < ($1.id ?? "") }) {
            if let index = centres.firstIndex(where: { isNear($0, listing.coordinate) }) {
                groups[index].append(listing)
                centres[index] = centre(of: groups[index])
            } else {
                groups.append([listing])
                centres.append(listing.coordinate)
            }
        }

        // Moving centres can bring two clusters together; merge until none overlap.
        var merged = true
        while merged {
            merged = false
            outer: for i in groups.indices {
                for j in groups.indices where j > i && isNear(centres[i], centres[j]) {
                    groups[i] += groups[j]
                    centres[i] = centre(of: groups[i])
                    groups.remove(at: j)
                    centres.remove(at: j)
                    merged = true
                    break outer
                }
            }
        }

        return zip(groups, centres).map { ActivityCluster(listings: $0, coordinate: $1) }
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
    var isFocused: FocusState<Bool>.Binding
    let onSubmit: () -> Void
    let onClear: () -> Void
    var onCancel: () -> Void = {}

    var body: some View {
        HStack(spacing: PHSpacing.xs) {
            HStack(spacing: PHSpacing.xs) {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.phInk2)
                TextField("Search an area…", text: $text)
                    .font(.phBody)
                    .focused(isFocused)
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
            .onTapGesture { isFocused.wrappedValue = true }
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .shadow(color: .black.opacity(0.08), radius: 8, y: 2)

            // A way out of typing without searching (tapping the map works too).
            if isFocused.wrappedValue {
                Button("Cancel") {
                    isFocused.wrappedValue = false
                    onCancel()
                }
                    .font(.phCallout)
                    .foregroundStyle(Color.phInk)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .background(Color.phSurface, in: Capsule())
                    .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.snappy, value: isFocused.wrappedValue)
    }
}
