import SwiftUI
import MapKit

/// Plan a day out: a few activities on one day, in the order the explorer chooses, with the
/// driving route between them. Every stop uses one of the activity's real sessions that day,
/// and it has to start after the explorer can get there: the previous session's end time,
/// plus a few minutes to leave, plus the drive. Reordering, adding a stop or changing the day
/// works the times out again.
struct PlanOutingView: View {
    struct Stop: Identifiable, Equatable {
        let listing: Listing
        /// Driving time from the previous stop (or from the explorer's location for stop 1).
        var driveMinutes: Int?
        /// The earliest the explorer can be there.
        var arrival: Date?
        /// The session they'd join; nil when none that day fits.
        var slot: ListingSlot?
        /// Why this stop doesn't work as planned, e.g. its last session starts too early.
        var problem: String?

        var id: String { listing.id ?? listing.title }
    }

    /// Time to finish up, get to the car and park at the next place.
    private static let changeoverMinutes = 10
    /// How early to arrive before a session starts.
    private static let arriveEarlyMinutes = 10

    @Environment(DiscoveryStore.self) private var store
    @Environment(ExplorerLocation.self) private var location
    @Environment(\.dismiss) private var dismiss
    @State private var stops: [Stop] = []
    @State private var routes: [TravelRoute] = []
    /// Drives already worked out, keyed by start → end, so reordering doesn't ask MapKit again.
    @State private var routeCache: [String: TravelRoute] = [:]
    @State private var camera: MapCameraPosition = .region(.bahrainOverview)
    @State private var showAddStop = false
    @State private var hasLoaded = false
    @State private var day: Date = PlanOutingView.comingSaturday()

    /// The coming Saturday (today only if it's Saturday morning, so the plan isn't in the past).
    private static func comingSaturday() -> Date {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        if calendar.component(.weekday, from: today) == 7 && calendar.component(.hour, from: .now) < 9 { return today }
        return calendar.nextDate(after: today, matching: DateComponents(weekday: 7), matchingPolicy: .nextTime) ?? today
    }

    /// The next two weeks, which is as far ahead as Discover loads sessions comfortably.
    private var dayOptions: [Date] {
        let today = Calendar.current.startOfDay(for: .now)
        return (0..<14).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    private var totalDriveMinutes: Int {
        Int((routes.reduce(0) { $0 + $1.travelTime } / 60).rounded())
    }

    /// "10:00 – 17:30" from the first session that fits to the last one.
    private var dayTimeRange: String? {
        let slots = stops.compactMap(\.slot)
        guard let first = slots.first, let last = slots.last else { return nil }
        return ProviderDateFormat.timeRange(first.startDate, last.endDate)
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
        // A different day can change which stops are reachable, so the drives change too.
        .onChange(of: day) { Task { await recalculate() } }
        .sheet(isPresented: $showAddStop) {
            AddStopSheet(listings: store.listings.filter { !sessions(for: $0).isEmpty && !stops.map(\.id).contains($0.id ?? $0.title) },
                         day: day) { listing in
                stops.insert(Stop(listing: listing), at: insertionIndex(for: listing))
                Task { await recalculate() }
            }
        }
    }

    // MARK: Map

    private var map: some View {
        Map(position: $camera) {
            if location.usesGPS {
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
                Menu {
                    Picker("Day", selection: $day) {
                        ForEach(dayOptions, id: \.self) { option in
                            Text(ProviderDateFormat.weekdayDate(option)).tag(option)
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text("Plan a day out • \(ProviderDateFormat.weekdayDate(day))")
                        Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                    }
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                    .frame(minHeight: 30)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel("Day: \(ProviderDateFormat.weekdayDate(day)). Change day")
                Text([stops.count == 1 ? "1 stop" : "\(stops.count) stops", dayTimeRange,
                      routes.isEmpty ? nil : "\(routes.contains(where: \.isEstimate) ? "≈ " : "")\(totalDriveMinutes) min driving"]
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
                                Text([stop.slot.map { ProviderDateFormat.timeRange($0.startDate, $0.endDate) } ?? "No time yet",
                                      stop.listing.area].joined(separator: " • "))
                                    .font(.phFootnote)
                                    .foregroundStyle(Color.phInk)
                                    .lineLimit(1)
                                // The drive line stays visible next to a waitlist warning.
                                if stop.slot != nil, let travel = travelText(for: stop, index: index) {
                                    Text(travel)
                                        .font(.phFootnote)
                                        .foregroundStyle(Color.phInk2)
                                        .lineLimit(1)
                                }
                                if let problem = stop.problem {
                                    Label(problem, systemImage: "exclamationmark.triangle.fill")
                                        .font(.phFootnote)
                                        .foregroundStyle(Color.phWarning)
                                        .lineLimit(2)
                                }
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
                .frame(height: min(CGFloat(stops.count), 3) * 100 + 8)
                .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
            }

            HStack(spacing: PHSpacing.s) {
                PHButton("Add stop", kind: .secondary) { showAddStop = true }
                PHButton(routeTarget.map { "Go to stop \($0.number)" } ?? "Start route") { startRoute() }
                    .disabled(routeTarget == nil)
            }
        }
        .padding(PHSpacing.l)
        .background(Color.phBackground, in: UnevenRoundedRectangle(topLeadingRadius: PHRadius.xl, topTrailingRadius: PHRadius.xl))
    }

    // MARK: Planning

    /// The listing's sessions on the chosen day, earliest first.
    private func sessions(for listing: Listing) -> [ListingSlot] {
        store.upcomingSlots(for: listing.id ?? "")
            .filter { Calendar.current.isDate($0.startDate, inSameDayAs: day) }
            .sorted { $0.startDate < $1.startDate }
    }

    /// Starts with up to three saved activities that run that day (or the nearest / most popular
    /// ones), ordered by their first session so the day flows naturally.
    private func initialStops() -> [Stop] {
        var pool = store.savedListings
        if let origin = location.origin {
            pool += store.listings.sorted { $0.distance(from: origin) < $1.distance(from: origin) }
        } else {
            pool += store.popular + store.listings
        }
        var seen = Set<String>()
        let picks = pool.filter { listing in
            !sessions(for: listing).isEmpty && seen.insert(listing.id ?? listing.title).inserted
        }
        return picks.prefix(3)
            .sorted { (sessions(for: $0).first?.startDate ?? .distantFuture) < (sessions(for: $1).first?.startDate ?? .distantFuture) }
            .map { Stop(listing: $0) }
    }

    /// Works out the times and the driving between the stops you can actually make. Each drive
    /// starts from the last stop you reach (or your location), so a skipped stop doesn't count.
    /// Drives MapKit hasn't given yet are estimated first, fetched, then the day is worked out again.
    private func recalculate() async {
        for _ in 0...stops.count {
            let missing = schedule()
            guard !missing.isEmpty else { break }
            for (from, to) in missing where routeCache[Self.routeKey(from, to)] == nil {
                routeCache[Self.routeKey(from, to)] = await TravelRoute.find(from: from, to: to)
            }
        }
        fitMap()
    }

    private static func routeKey(_ from: CLLocationCoordinate2D, _ to: CLLocationCoordinate2D) -> String {
        String(format: "%.5f,%.5f>%.5f,%.5f", from.latitude, from.longitude, to.latitude, to.longitude)
    }

    /// Picks each stop's session in order. Stop 1: the first session that day (from now on if
    /// it's today, leaving time to drive there). Every later stop: the first session that starts
    /// after the previous session ends + changeover + the drive. A full session is only used when
    /// nothing else fits, and is flagged. Returns the drives it had to estimate.
    @discardableResult
    private func schedule() -> [(CLLocationCoordinate2D, CLLocationCoordinate2D)] {
        let calendar = Calendar.current
        var readyAt = calendar.isDateInToday(day) ? Date.now : (calendar.date(byAdding: .hour, value: 8, to: day) ?? day)
        var here = location.userCoordinate
        var isFirst = true
        var missing: [(CLLocationCoordinate2D, CLLocationCoordinate2D)] = []
        var usedRoutes: [TravelRoute] = []

        for index in stops.indices {
            let destination = stops[index].listing.coordinate
            var leg: TravelRoute?
            if let here {
                leg = routeCache[Self.routeKey(here, destination)]
                if leg == nil {
                    missing.append((here, destination))
                    leg = TravelRoute.estimate(from: here, to: destination, transport: .automobile, destinationName: "")
                }
            }
            stops[index].driveMinutes = leg?.minutes

            let drive = Double(leg?.minutes ?? 0) * 60
            let arrival = readyAt.addingTimeInterval(drive + (isFirst ? 0 : Double(Self.changeoverMinutes) * 60))
            let daySessions = sessions(for: stops[index].listing)
            let reachable = daySessions.filter { $0.startDate >= arrival }
            stops[index].arrival = arrival

            if let slot = reachable.first(where: { !$0.isFull }) ?? reachable.first {
                stops[index].slot = slot
                stops[index].problem = slot.isFull ? "The sessions you can make are full, so you'd join the waitlist" : nil
                if isFirst {
                    // Leave home so you get there a little before it starts, not at 8 am.
                    stops[index].arrival = slot.startDate.addingTimeInterval(-Double(Self.arriveEarlyMinutes) * 60)
                }
                if let leg { usedRoutes.append(leg) }
                readyAt = slot.endDate
                here = destination
                isFirst = false
            } else {
                stops[index].slot = nil
                if let last = daySessions.last {
                    stops[index].problem = "Last session starts \(ProviderDateFormat.time(last.startDate)), you can't get there before \(ProviderDateFormat.time(arrival))"
                } else {
                    stops[index].problem = "No sessions on \(ProviderDateFormat.weekdayDate(day))"
                }
            }
        }
        routes = usedRoutes
        return missing
    }

    /// Where a newly added stop goes: before the first stop whose earliest session that day
    /// starts later, so the day stays in time order instead of the new stop always going last.
    private func insertionIndex(for listing: Listing) -> Int {
        guard let start = sessions(for: listing).first?.startDate else { return stops.count }
        return stops.firstIndex { (sessions(for: $0.listing).first?.startDate ?? .distantFuture) > start } ?? stops.count
    }

    /// Zooms the map to the explorer and every stop, keeping them in the part of the screen
    /// above the stops panel.
    private func fitMap() {
        var points = stops.map(\.listing.coordinate)
        if let here = location.userCoordinate { points.append(here) }
        guard let minLat = points.map(\.latitude).min(), let maxLat = points.map(\.latitude).max(),
              let minLon = points.map(\.longitude).min(), let maxLon = points.map(\.longitude).max() else { return }
        // The stops panel covers roughly the bottom half, so the points get the top part only.
        let latitudeDelta = max((maxLat - minLat) * 1.3, 0.02) / 0.4
        let longitudeDelta = max((maxLon - minLon) * 1.4, 0.02)
        let centre = CLLocationCoordinate2D(latitude: maxLat + latitudeDelta * 0.2 - latitudeDelta / 2,
                                            longitude: (minLon + maxLon) / 2)
        withAnimation(.smooth) {
            camera = .region(MKCoordinateRegion(center: centre,
                                                span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)))
        }
    }

    /// "Leave 09:20 • 30 min drive" for the first stop, "25 min drive • there by 13:05" after that.
    private func travelText(for stop: Stop, index: Int) -> String? {
        guard let arrival = stop.arrival else { return nil }
        let isFirstPlanned = stops.prefix(index).allSatisfy { $0.slot == nil }
        if isFirstPlanned {
            guard let drive = stop.driveMinutes else { return "Be there by \(ProviderDateFormat.time(arrival))" }
            let leave = arrival.addingTimeInterval(-Double(drive) * 60)
            return "Leave \(ProviderDateFormat.time(leave)) • \(drive) min drive"
        }
        let drive = stop.driveMinutes.map { "\($0) min drive" } ?? "Short drive"
        return "\(drive) • there by \(ProviderDateFormat.time(arrival))"
    }

    /// The first stop you can actually make; Apple Maps only takes one destination from an app.
    private var routeTarget: (number: Int, stop: Stop)? {
        stops.firstIndex { $0.slot != nil }.map { ($0 + 1, stops[$0]) }
    }

    /// Opens Apple Maps with driving directions to the first stop you can make.
    private func startRoute() {
        guard let target = routeTarget?.stop else { return }
        let item = MKMapItem(location: CLLocation(latitude: target.listing.latitude, longitude: target.listing.longitude), address: nil)
        item.name = target.listing.title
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

/// Pick another activity to add to the day out. Only activities with a session that day are listed.
struct AddStopSheet: View {
    let listings: [Listing]
    let day: Date
    let onAdd: (Listing) -> Void

    @Environment(DiscoveryStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.s) {
                    Text(listings.isEmpty ? "No other activities have sessions on \(ProviderDateFormat.weekdayDate(day))."
                                          : "Activities with a session on \(ProviderDateFormat.weekdayDate(day))")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                    ForEach(listings) { listing in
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
