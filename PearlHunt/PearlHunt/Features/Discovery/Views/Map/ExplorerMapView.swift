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
    @State private var showSetLocation = false
    @State private var hasCentredOnUser = false

    private var needsPrompt: Bool {
        location.authorization == .notDetermined && !location.hasAnsweredPrompt
    }

    private var filtered: [Listing] {
        store.listings.filter { category?.matches($0) ?? true }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                map
                    .ignoresSafeArea(edges: .top)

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
            .animation(.snappy, value: needsPrompt)
            .animation(.snappy, value: selectedId)
        }
    }

    // MARK: Map

    private var map: some View {
        Map(position: $position, interactionModes: needsPrompt ? [] : .all) {
            if location.isAuthorized {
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
        }
        .onTapGesture { selectedId = nil }
    }

    // MARK: Overlays

    private var topControls: some View {
        VStack(spacing: PHSpacing.s) {
            MapSearchField(text: $areaText) {
                Task { await searchArea() }
            } onClear: {
                areaText = ""
                location.setSearchedArea(nil)
            }
            .padding(.horizontal, PHSpacing.l)

            CategoryChipRow(categories: DiscoverCategory.mapChips, selected: category) { chip in
                withAnimation(.snappy) {
                    category = chip
                    selectedId = nil
                }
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
    }

    // MARK: Actions

    private func centreOnUserOnce() {
        guard !hasCentredOnUser, let coordinate = location.userCoordinate else { return }
        hasCentredOnUser = true
        withAnimation(.smooth) { position = .region(.around(coordinate, span: 0.12)) }
    }

    /// Recentres the map on the explorer (or their manual area).
    private func nearMe() {
        if location.searchedArea != nil {
            areaText = ""
            location.setSearchedArea(nil)
        }
        guard let coordinate = location.userCoordinate else {
            showSetLocation = true
            return
        }
        withAnimation(.smooth) { position = .region(.around(coordinate)) }
    }

    /// Moves the map to a typed area; distances are then measured from there.
    private func searchArea() async {
        let text = areaText.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, let place = await PlaceSuggestions.search(text) else { return }
        location.setSearchedArea(place)
        selectedId = nil
        withAnimation(.smooth) { position = .region(.around(place.coordinate, span: 0.08)) }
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
