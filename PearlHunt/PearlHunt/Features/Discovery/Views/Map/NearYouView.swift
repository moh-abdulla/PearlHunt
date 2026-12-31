import SwiftUI
import MapKit

/// Near you: after Near me is tapped, the map shrinks to the top and activities are listed
/// from nearest to furthest.
struct NearYouView: View {
    let origin: CLLocationCoordinate2D
    let category: DiscoverCategory?
    let onShowMap: () -> Void

    @Environment(DiscoveryStore.self) private var store
    @Environment(ExplorerLocation.self) private var location

    private var sorted: [(listing: Listing, distance: Double)] {
        store.listings
            .filter { category?.matches($0) ?? true }
            .map { ($0, $0.distance(from: origin)) }
            .sorted { $0.1 < $1.1 }
    }

    /// Fits the explorer and their three nearest activities.
    private var previewRegion: MKCoordinateRegion {
        let points = [origin] + sorted.prefix(3).map(\.listing.coordinate)
        let latitudes = points.map(\.latitude)
        let longitudes = points.map(\.longitude)
        let centre = CLLocationCoordinate2D(latitude: (latitudes.max()! + latitudes.min()!) / 2,
                                            longitude: (longitudes.max()! + longitudes.min()!) / 2)
        let span = max(latitudes.max()! - latitudes.min()!, longitudes.max()! - longitudes.min()!) * 2.2
        // Nudge the camera up a little so pins (which point down) aren't cut off at the top.
        let lifted = CLLocationCoordinate2D(latitude: centre.latitude + span * 0.08, longitude: centre.longitude)
        return .around(lifted, span: max(span, 0.03))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.s) {
                HStack {
                    Text("Near you")
                        .font(.phTitle1)
                        .foregroundStyle(Color.phInk)
                    Spacer()
                    // Goes back to the full map (it used to say "Near me" again, which wasn't clear).
                    Button(action: onShowMap) {
                        Label("Show map", systemImage: "map")
                            .font(.phCallout)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .background(Color(hex: 0x1E1A18), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Show full map")
                }
                .padding(.top, PHSpacing.s)

                Map(initialPosition: .region(previewRegion), interactionModes: []) {
                    if location.usesGPS && location.searchedArea == nil {
                        UserAnnotation()
                    } else {
                        Annotation("", coordinate: origin) { ManualLocationDot() }
                            .annotationTitles(.hidden)
                    }
                    ForEach(sorted.prefix(10), id: \.listing.id) { item in
                        Annotation("", coordinate: item.listing.coordinate, anchor: .bottom) {
                            ActivityMapPin(category: item.listing.categoryKind)
                                .scaleEffect(0.75)
                                .accessibilityLabel(item.listing.title)
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .mapStyle(.standard(pointsOfInterest: .excludingAll))
                .frame(height: 200)
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                .accessibilityLabel("Map of activities near you")

                Text(category.map { "Sorted by distance • \($0.rawValue)" } ?? "Sorted by distance").phOverline()
                    .padding(.top, PHSpacing.xs)

                ForEach(sorted, id: \.listing.id) { item in
                    NavigationLink(value: DiscoveryRoute.detail(item.listing.id ?? "")) {
                        ActivityRow(listing: item.listing, trailing: AnyView(
                            Text(distanceText(item.distance))
                                .font(.phSubhead)
                                .foregroundStyle(Color.phInk)
                        ))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.bottom, PHSpacing.xl)
        }
        .phScreenBackground()
    }
}

/// "No activities in this area" shown over the map, with Zoom out.
struct NoActivitiesCard: View {
    let onZoomOut: () -> Void

    var body: some View {
        VStack(spacing: PHSpacing.s) {
            Image(systemName: "map")
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(Color.phInk2)
                .frame(width: 52, height: 52)
                .background(Color.phSand, in: Circle())
            Text("No activities in this area")
                .font(.phHeadline)
                .foregroundStyle(Color.phInk)
            Text("Zoom out or try a different category to see what's nearby.")
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            Button(action: onZoomOut) {
                Text("Zoom out")
                    .font(.phCallout)
                    .foregroundStyle(Color.phInk)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous).strokeBorder(Color.phInk, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: 330)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 18, y: 6)
    }
}
