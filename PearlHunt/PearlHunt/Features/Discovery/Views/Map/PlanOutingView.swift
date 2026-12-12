import SwiftUI
import MapKit

/// Plan a day out: up to a few activities on one day (the next Saturday), in the order the
/// explorer chooses, with the driving route between them and the time each one starts.
struct PlanOutingView: View {
    struct Stop: Identifiable, Equatable {
        let listing: Listing
        var start: Date
        var driveMinutes: Int?

        var id: String { listing.id ?? listing.title }
    }

    @Environment(DiscoveryStore.self) private var store
    @Environment(ExplorerLocation.self) private var location
    @Environment(\.dismiss) private var dismiss
    @State private var stops: [Stop] = []
    @State private var routes: [TravelRoute] = []
    @State private var showAddStop = false
    @State private var hasLoaded = false

    /// The coming Saturday (today only if it's Saturday morning, so the plan isn't in the past).
    private let day: Date = {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        if calendar.component(.weekday, from: today) == 7 && calendar.component(.hour, from: .now) < 9 { return today }
        return calendar.nextDate(after: today, matching: DateComponents(weekday: 7), matchingPolicy: .nextTime) ?? today
    }()

    private var totalDriveMinutes: Int {
        Int((routes.reduce(0) { $0 + $1.travelTime } / 60).rounded())
    }

    var body: some View {
        ZStack(alignment: .top) {
            map.ignoresSafeArea()
            header
        }
        .safeAreaInset(edge: .bottom) { panel }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .task {
            guard !hasLoaded else { return }
            hasLoaded = true
            stops = initialStops()
            await recalculate()
        }
        .sheet(isPresented: $showAddStop) {
            AddStopSheet(excluded: Set(stops.map(\.id))) { listing in
                stops.append(Stop(listing: listing, start: suggestedStart(for: listing, index: stops.count)))
                Task { await recalculate() }
            }
        }
    }

    // MARK: Map

    private var map: some View {
        Map(initialPosition: .region(.bahrainOverview)) {
            if location.isAuthorized {
                UserAnnotation()
            } else if let origin = location.userCoordinate {
                Annotation("", coordinate: origin) { ManualLocationDot() }
                    .annotationTitles(.hidden)
            }
            ForEach(Array(routes.enumerated()), id: \.offset) { _, route in
                MapPolyline(coordinates: route.coordinates)
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            }
            ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                Annotation(stop.listing.title, coordinate: stop.listing.coordinate) {
                    NumberBadge(number: index + 1, size: 32)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }

    private var header: some View {
        HStack(alignment: .top, spacing: PHSpacing.s) {
            Button { dismiss() } label: {
                CircleIconButton(systemImage: "chevron.left", label: "Back")
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text("Plan a day out • \(ProviderDateFormat.weekdayDate(day))")
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Text("\(stops.count) stops • \(routes.contains(where: \.isEstimate) ? "≈ " : "")\(totalDriveMinutes) min driving in total")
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

    // MARK: Panel

    private var panel: some View {
        VStack(spacing: PHSpacing.s) {
            if stops.isEmpty {
                Text("Add activities to plan your day.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .frame(maxWidth: .infinity, minHeight: 80)
            } else {
                List {
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                        HStack(spacing: PHSpacing.s) {
                            NumberBadge(number: index + 1, size: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(stop.listing.title)
                                    .font(.phBody)
                                    .foregroundStyle(Color.phInk)
                                    .lineLimit(1)
                                Text([ProviderDateFormat.time(stop.start), stop.listing.area,
                                      stop.driveMinutes.map { "\($0) min drive" }].compactMap { $0 }.joined(separator: " • "))
                                    .font(.phFootnote)
                                    .foregroundStyle(Color.phInk2)
                                    .lineLimit(1)
                            }
                            .padding(.vertical, 4)
                        }
                        .listRowBackground(Color.phSurface)
                    }
                    .onMove { from, to in
                        stops.move(fromOffsets: from, toOffset: to)
                        Task { await recalculate() }
                    }
                    .onDelete { offsets in
                        stops.remove(atOffsets: offsets)
                        Task { await recalculate() }
                    }
                }
                .listStyle(.plain)
                .environment(\.editMode, .constant(.active))
                .frame(height: min(CGFloat(stops.count), 3) * 76 + 8)
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
            }

            HStack(spacing: PHSpacing.s) {
                PHButton("Add stop", kind: .secondary) { showAddStop = true }
                PHButton("Start route") { startRoute() }
                    .disabled(stops.isEmpty)
            }
        }
        .padding(PHSpacing.l)
        .background(Color.phBackground, in: UnevenRoundedRectangle(topLeadingRadius: PHRadius.xl, topTrailingRadius: PHRadius.xl))
    }

    // MARK: Planning

    /// Starts with the explorer's saved activities, or the three nearest ones.
    private func initialStops() -> [Stop] {
        var picks = Array(store.savedListings.prefix(3))
        if picks.isEmpty, let origin = location.origin {
            picks = Array(store.listings.sorted { $0.distance(from: origin) < $1.distance(from: origin) }.prefix(3))
        } else if picks.isEmpty {
            picks = Array(store.popular.prefix(3))
        }
        return picks.enumerated()
            .map { Stop(listing: $1, start: suggestedStart(for: $1, index: $0)) }
            .sorted { $0.start < $1.start }
    }

    /// The listing's session that day, otherwise 10:00, 13:30, 17:00… in order.
    private func suggestedStart(for listing: Listing, index: Int) -> Date {
        let calendar = Calendar.current
        if let slot = store.upcomingSlots(for: listing.id ?? "").first(where: { calendar.isDate($0.startDate, inSameDayAs: day) }) {
            return slot.startDate
        }
        let minutes = [600, 810, 1020, 1200][min(index, 3)]   // 10:00, 13:30, 17:00, 20:00
        return calendar.date(byAdding: .minute, value: minutes, to: day) ?? day
    }

    /// Works out the driving route: your location → stop 1 → stop 2 → …
    private func recalculate() async {
        var points = stops.map(\.listing.coordinate)
        if let origin = location.userCoordinate { points.insert(origin, at: 0) }
        var newRoutes: [TravelRoute] = []
        var minutes: [String: Int] = [:]
        for index in points.indices.dropLast() {
            let route = await TravelRoute.find(from: points[index], to: points[index + 1])
            newRoutes.append(route)
            let stopIndex = location.userCoordinate == nil ? index + 1 : index
            if stopIndex < stops.count {
                minutes[stops[stopIndex].id] = route.minutes
            }
        }
        routes = newRoutes
        for index in stops.indices {
            stops[index].driveMinutes = minutes[stops[index].id]
        }
    }

    /// Opens Apple Maps with directions to the first stop.
    private func startRoute() {
        guard let first = stops.first else { return }
        let item = MKMapItem(location: CLLocation(latitude: first.listing.latitude, longitude: first.listing.longitude), address: nil)
        item.name = first.listing.title
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}

/// A red circle with a white number, used for stops on the map and in the list.
struct NumberBadge: View {
    let number: Int
    var size: CGFloat = 30

    var body: some View {
        Text("\(number)")
            .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Color(hex: 0xC8102E), in: Circle())
            .overlay(Circle().strokeBorder(.white, lineWidth: 2))
            .accessibilityLabel("Stop \(number)")
    }
}

/// Pick another activity to add to the day out.
struct AddStopSheet: View {
    let excluded: Set<String>
    let onAdd: (Listing) -> Void

    @Environment(DiscoveryStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PHSpacing.s) {
                    ForEach(store.listings.filter { !excluded.contains($0.id ?? $0.title) }) { listing in
                        Button {
                            onAdd(listing)
                            dismiss()
                        } label: {
                            ActivityRow(listing: listing, distance: store.distance(to: listing),
                                        trailing: AnyView(Image(systemName: "plus.circle.fill")
                                            .font(.system(size: 22))
                                            .foregroundStyle(Color.phBrand)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .navigationTitle("Add a stop")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
