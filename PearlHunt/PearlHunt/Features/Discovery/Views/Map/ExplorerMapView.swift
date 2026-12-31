import SwiftUI
import MapKit

/// The Explorer's Map tab: activity pins grouped into numbered clusters, an area search,
/// category chips, a mini-card for the tapped pin and the Near me button.
/// The first time it opens it asks for location access; if that's declined the explorer
/// sets an area by hand instead.
struct ExplorerMapView: View {
    @Environment(SessionStore.self) private var session
    @Environment(DiscoveryStore.self) private var store
    @Environment(ExplorerLocation.self) private var location

    @State private var position: MapCameraPosition = .region(.bahrainOverview)
    @State private var region: MKCoordinateRegion = .bahrainOverview
    @State private var category: DiscoverCategory?
    @State private var selectedId: String?
    @State private var areaText = ""
    @FocusState private var isAreaFieldFocused: Bool
    @State private var showSetLocation = false
    @State private var hasCentredOnUser = false
    @State private var showNearList = false
    /// Centre of the map when results were last worked out; moving away shows "Search this area".
    @State private var resultsCentre: CLLocationCoordinate2D?
    @State private var showSearchThisArea = false
    @State private var showNoActivities = false

    private var needsPrompt: Bool {
        location.authorization == .notDetermined && !location.hasAnsweredPrompt
    }

    private var filtered: [Listing] {
        store.listings.filter { category?.matches($0) ?? true }
    }

    var body: some View {
        NavigationStack {
            Group {
                if showNearList, let origin = location.origin {
                    NearYouView(origin: origin, category: category) {
                        withAnimation(.snappy) { showNearList = false }
                    }
                    .transition(.opacity)
                } else {
                    mapScreen
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: DiscoveryRoute.self) { $0.destination }
            .navigationDestination(isPresented: $showSetLocation) { SetLocationView() }
            .task {
                if store.phase == .idle { await store.load(for: session.currentUser) }
                if location.isDenied && location.manualPlace == nil { showSetLocation = true }
                centreOnUserOnce()
            }
            .onChange(of: location.revision) {
                if location.isDenied && location.manualPlace == nil && location.hasAnsweredPrompt {
                    showSetLocation = true
                }
                centreOnUserOnce()
            }
        }
    }

    private var mapScreen: some View {
        ZStack {
            map
                .ignoresSafeArea(edges: .top)

            if showNoActivities {
                NoActivitiesCard {
                    zoomOut()
                }
                .padding(.horizontal, PHSpacing.l)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
            }

            if needsPrompt {
                Color.black.opacity(0.35).ignoresSafeArea()
                LocationPromptCard {
                    location.requestPermission()
                } onDecline: {
                    location.markPromptAnswered()
                    showSetLocation = true
                }
                .padding(.horizontal, PHSpacing.l)
                .transition(.scale(scale: 0.94).combined(with: .opacity))
            }
        }
        .safeAreaInset(edge: .top) {
            topControls
                .opacity(needsPrompt ? 0.5 : 1)
                .disabled(needsPrompt)
        }
        .safeAreaInset(edge: .bottom) {
            if !needsPrompt { bottomControls }
        }
        .animation(.snappy, value: needsPrompt)
        .animation(.snappy, value: selectedId)
        .animation(.snappy, value: showNoActivities)
        .animation(.snappy, value: showSearchThisArea)
    }

    // MARK: Map

    private var map: some View {
        Map(position: $position, interactionModes: needsPrompt ? [] : .all) {
            if location.usesGPS {
                UserAnnotation()
            } else if let place = location.manualPlace {
                Annotation("", coordinate: place.coordinate) { ManualLocationDot() }
                    .annotationTitles(.hidden)
            }

            ForEach(ActivityCluster.make(from: filtered, in: region)) { cluster in
                if let listing = cluster.single {
                    Annotation(listing.title, coordinate: cluster.coordinate, anchor: .bottom) {
                        ActivityMapPin(category: listing.categoryKind, isSelected: listing.id == selectedId)
                            .onTapGesture { selectedId = listing.id }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityLabel(listing.title)
                    }
                    .annotationTitles(.hidden)
                } else {
                    Annotation("", coordinate: cluster.coordinate) {
                        ClusterBubble(count: cluster.listings.count)
                            .onTapGesture {
                                resultsCentre = cluster.coordinate
                                withAnimation(.smooth) { position = .region(cluster.region) }
                            }
                            .accessibilityAddTraits(.isButton)
                    }
                    .annotationTitles(.hidden)
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .mapControls { }
        .onMapCameraChange(frequency: .onEnd) { context in
            region = context.region
            guard let centre = resultsCentre else {
                resultsCentre = context.region.center
                return
            }
            // Offer "Search this area" once the map has moved about a third of the screen.
            let moved = abs(centre.latitude - context.region.center.latitude) > context.region.span.latitudeDelta / 3
                || abs(centre.longitude - context.region.center.longitude) > context.region.span.longitudeDelta / 3
            if moved { showSearchThisArea = true }
        }
        .onTapGesture {
            selectedId = nil
            isAreaFieldFocused = false
        }
    }

    // MARK: Overlays

    private var topControls: some View {
        VStack(spacing: PHSpacing.s) {
            HStack(spacing: PHSpacing.xs) {
                MapSearchField(text: $areaText, isFocused: $isAreaFieldFocused) {
                    isAreaFieldFocused = false
                    Task { await searchArea() }
                } onClear: {
                    areaText = ""
                    showNoActivities = false
                    location.setSearchedArea(nil)
                } onCancel: {
                    // Put back the area being shown (or nothing), not the half-typed text.
                    areaText = location.searchedArea.map { $0.name == "This area" ? "" : $0.name } ?? ""
                }
                if !isAreaFieldFocused {
                    // Choose where distances are measured from, even with location on.
                    Button { showSetLocation = true } label: {
                        CircleIconButton(systemImage: location.prefersManualPlace ? "mappin.circle.fill" : "mappin.and.ellipse",
                                         label: "Set location")
                            .shadow(color: .black.opacity(0.08), radius: 8, y: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, PHSpacing.l)
            // The map stays full screen on iPad, but the search field doesn't stretch across it.
            .frame(maxWidth: PHLayout.readableWidth)

            CategoryChipRow(categories: DiscoverCategory.mapChips, selected: category) { chip in
                withAnimation(.snappy) {
                    category = chip
                    selectedId = nil
                    // Say so when the chosen category has nothing in the part of the map on screen.
                    checkForActivities(in: region)
                }
            }
            .frame(maxWidth: PHLayout.readableWidth)

            if showSearchThisArea {
                Button(action: searchThisArea) {
                    Text("Search this area")
                        .font(.phCallout)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(Color(hex: 0x1E1A18), in: Capsule())
                        .shadow(color: .black.opacity(0.15), radius: 6, y: 2)
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.top, PHSpacing.xs)
    }

    @ViewBuilder
    private var bottomControls: some View {
        VStack(spacing: PHSpacing.s) {
            if let id = selectedId, let listing = store.listing(id: id) {
                NavigationLink(value: DiscoveryRoute.detail(id)) {
                    PinMiniCard(listing: listing, distance: store.distance(to: listing))
                }
                .buttonStyle(.plain)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                HStack {
                    NavigationLink(value: DiscoveryRoute.planOuting) {
                        Label("Plan outing", systemImage: "location.north")
                            .font(.phCallout)
                            .foregroundStyle(Color.phInk)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(Color.phSurface, in: Capsule())
                            .shadow(color: .black.opacity(0.12), radius: 8, y: 2)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                    Button(action: nearMe) {
                        Label("Near me", systemImage: "location")
                            .font(.phCallout)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 18)
                            .frame(minHeight: 44)
                            .background(Color(hex: 0x1E1A18), in: Capsule())
                            .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, PHSpacing.l)
        .padding(.bottom, PHSpacing.s)
        // On iPad keep the buttons in the same centre column as the search field.
        .frame(maxWidth: PHLayout.readableWidth)
    }

    // MARK: Actions

    private func centreOnUserOnce() {
        guard !hasCentredOnUser, let coordinate = location.userCoordinate else { return }
        hasCentredOnUser = true
        resultsCentre = coordinate
        withAnimation(.smooth) { position = .region(.around(coordinate, span: 0.12)) }
    }

    /// Recentres on the explorer (or their manual area) and lists activities by distance.
    private func nearMe() {
        isAreaFieldFocused = false
        if location.searchedArea != nil {
            areaText = ""
            location.setSearchedArea(nil)
        }
        guard let coordinate = location.userCoordinate else {
            showSetLocation = true
            return
        }
        showNoActivities = false
        showSearchThisArea = false
        resultsCentre = coordinate
        position = .region(.around(coordinate))
        withAnimation(.snappy) { showNearList = true }
    }

    /// Works out results for the part of the map on screen; distances stay measured from the explorer.
    private func searchThisArea() {
        isAreaFieldFocused = false
        areaText = ""   // the typed area no longer describes what's on screen
        resultsCentre = region.center
        showSearchThisArea = false
        selectedId = nil
        location.setSearchedArea(ExplorerLocation.Place(name: "This area", latitude: region.center.latitude,
                                                        longitude: region.center.longitude))
        checkForActivities(in: region)
    }

    private func checkForActivities(in region: MKCoordinateRegion) {
        showNoActivities = !filtered.contains { region.contains($0.coordinate) }
    }

    /// Widens the map so nearby activities appear.
    private func zoomOut() {
        let span = min(region.span.latitudeDelta * 4, 1.2)
        let wider = MKCoordinateRegion(center: region.center, span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span))
        showNoActivities = false
        withAnimation(.smooth) { position = .region(wider) }
    }

    /// Moves the map to a typed area; distances stay measured from the explorer.
    private func searchArea() async {
        let text = areaText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let place = await PlaceSuggestions.search(text) else { return }
        location.setSearchedArea(place)
        selectedId = nil
        showSearchThisArea = false
        let target = MKCoordinateRegion.around(place.coordinate, span: 0.08)
        resultsCentre = place.coordinate
        withAnimation(.smooth) { position = .region(target) }
        checkForActivities(in: target)
    }
}

/// "Allow “PearlHunt” to use your location?" shown over the dimmed map before the system prompt.
struct LocationPromptCard: View {
    let onAllow: () -> Void
    let onDecline: () -> Void

    var body: some View {
        PHDialogCard(systemImage: "location", iconTint: .phBrand, iconBackground: .phBrandTint,
                     title: "Allow “PearlHunt” to use your location?",
                     message: "We use it to show activities near you and how far away they are. You can change this anytime in Settings.") {
            VStack(spacing: PHSpacing.s) {
                PHButton("Allow while using app", action: onAllow)
                PHButton("Don't allow", kind: .secondary, action: onDecline)
            }
        }
    }
}
