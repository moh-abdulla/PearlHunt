import SwiftUI
import MapKit

/// Directions from the explorer to an activity: the route on the map, travel time by car,
/// walking or taxi, the first steps, Open in Maps and Share ETA.
struct DirectionsView: View {
    enum Mode: String, CaseIterable {
        case car = "Car"
        case walk = "Walk"
        case taxi = "Taxi"

        var transport: MKDirectionsTransportType { self == .walk ? .walking : .automobile }
        var launchMode: String { self == .walk ? MKLaunchOptionsDirectionsModeWalking : MKLaunchOptionsDirectionsModeDriving }
    }

    let listingId: String

    @Environment(DiscoveryStore.self) private var store
    @Environment(ExplorerLocation.self) private var location
    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .car
    @State private var route: TravelRoute?
    @State private var isLoading = false

    private var listing: Listing? { store.listing(id: listingId) }

    var body: some View {
        ZStack(alignment: .top) {
            if let listing {
                map(listing)
                    .ignoresSafeArea()
                header(listing)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let listing { panel(listing) }
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task(id: mode) { await loadRoute() }
    }

    // MARK: Map

    private func map(_ listing: Listing) -> some View {
        Map(initialPosition: .region(fittingRegion(listing))) {
            if location.isAuthorized {
                UserAnnotation()
            } else if let origin = location.userCoordinate {
                Annotation("", coordinate: origin) { ManualLocationDot() }
                    .annotationTitles(.hidden)
            }
            if let route {
                MapPolyline(coordinates: route.coordinates)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
            }
            Annotation(listing.title, coordinate: listing.coordinate, anchor: .bottom) {
                ActivityMapPin(category: listing.categoryKind, isSelected: true)
            }
            .annotationTitles(.hidden)
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }

    private func fittingRegion(_ listing: Listing) -> MKCoordinateRegion {
        guard let origin = location.userCoordinate else { return .around(listing.coordinate) }
        let centre = CLLocationCoordinate2D(latitude: (origin.latitude + listing.latitude) / 2,
                                            longitude: (origin.longitude + listing.longitude) / 2)
        let span = max(max(abs(origin.latitude - listing.latitude), abs(origin.longitude - listing.longitude)) * 2.6, 0.03)
        // Shift the camera south so the whole route sits above the bottom panel.
        let shifted = CLLocationCoordinate2D(latitude: centre.latitude - span * 0.22, longitude: centre.longitude)
        return .around(shifted, span: span)
    }

    private func header(_ listing: Listing) -> some View {
        HStack(alignment: .top, spacing: PHSpacing.s) {
            Button { dismiss() } label: {
                CircleIconButton(systemImage: "chevron.left", label: "Back")
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text("Your location → \(destinationName(listing))")
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                    .lineLimit(1)
                // Straight-line, like every other screen; the road distance is shown with the route below.
                Text([listing.area, store.distance(to: listing).map { "\(distanceText($0)) away" }]
                        .compactMap { $0 }.joined(separator: " • "))
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
            }
            .padding(PHSpacing.s)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .shadow(color: .black.opacity(0.1), radius: 8, y: 2)
        }
        .padding(.horizontal, PHSpacing.l)
        .padding(.top, PHSpacing.xs)
    }

    /// "Clay Studio" from "Clay Studio, A'Ali".
    private func destinationName(_ listing: Listing) -> String {
        listing.locationName.split(separator: ",").first.map(String.init) ?? listing.locationName
    }

    // MARK: Panel

    private func panel(_ listing: Listing) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            Picker("Travel by", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
            }
            .pickerStyle(.segmented)

            if location.userCoordinate == nil {
                Text("Turn on location or set your area on the Map to get directions.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
            } else if isLoading {
                ProgressView().frame(maxWidth: .infinity, minHeight: 80)
            } else if let route {
                HStack(alignment: .firstTextBaseline, spacing: PHSpacing.xs) {
                    Text("\(route.isEstimate ? "≈ " : "")\(route.durationText)")
                        .font(.phTitle1)
                        .foregroundStyle(Color.phInk)
                    Text("• \(distanceText(route.distance / 1000)) by road\(route.name.isEmpty ? "" : " via \(route.name)")")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                if route.isEstimate {
                    Text("Estimated time — Apple Maps doesn't give turn-by-turn directions here yet.")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                if mode == .taxi {
                    Text("Taxi time is about the same as driving. Fares are paid to the driver.")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                let steps = route.steps.prefix(2)
                if !steps.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                            HStack(spacing: PHSpacing.s) {
                                Image(systemName: index == 0 ? "location.north" : "arrow.down")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(Color.phInk)
                                    .frame(width: 36, height: 36)
                                    .background(Color.phSand, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.instruction)
                                        .font(.phBody)
                                        .foregroundStyle(Color.phInk)
                                    Text(distanceText(step.distance / 1000))
                                        .font(.phFootnote)
                                        .foregroundStyle(Color.phInk2)
                                }
                                Spacer()
                            }
                            .padding(PHSpacing.s)
                        }
                    }
                    .phCard(padding: 0)
                }
            }

            HStack(spacing: PHSpacing.s) {
                PHButton("Open in Maps") { openInMaps(listing) }
                ShareLink(item: etaMessage(listing)) {
                    Text("Share ETA")
                        .font(.phButton)
                        .frame(maxWidth: .infinity, minHeight: 52)
                }
                .buttonStyle(PHButtonStyle(kind: .secondary))
            }
        }
        .padding(PHSpacing.l)
        .background(Color.phBackground, in: UnevenRoundedRectangle(topLeadingRadius: PHRadius.xl, topTrailingRadius: PHRadius.xl))
    }

    private func etaMessage(_ listing: Listing) -> String {
        guard let route else { return "I'm heading to \(listing.title) at \(listing.locationName)." }
        let arrival = Date.now.addingTimeInterval(route.travelTime)
        return "I'm on my way to \(listing.title) at \(listing.locationName) — arriving around \(ProviderDateFormat.time(arrival))."
    }

    // MARK: Routing

    private func loadRoute() async {
        guard let listing, let origin = location.userCoordinate else { return }
        isLoading = true
        defer { isLoading = false }
        route = await TravelRoute.find(from: origin, to: listing.coordinate, transport: mode.transport,
                                       destinationName: destinationName(listing))
    }

    private func openInMaps(_ listing: Listing) {
        let item = MKMapItem(location: CLLocation(latitude: listing.latitude, longitude: listing.longitude), address: nil)
        item.name = listing.locationName
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: mode.launchMode])
    }
}
