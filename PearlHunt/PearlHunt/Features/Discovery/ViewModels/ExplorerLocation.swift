import Foundation
import CoreLocation
import MapKit
import Observation

/// Where the explorer is: their GPS location when allowed, otherwise an area they typed
/// (e.g. "Saar"), so the map and distances still work without GPS. The manual area is
/// saved on the phone.
@MainActor
@Observable
final class ExplorerLocation: NSObject {
    struct Place: Codable, Equatable {
        var name: String
        var latitude: Double
        var longitude: Double

        var coordinate: CLLocationCoordinate2D {
            CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        }
    }

    private(set) var authorization: CLAuthorizationStatus
    private(set) var current: CLLocationCoordinate2D?
    private(set) var manualPlace: Place?
    /// True when the explorer chose an area by hand on Set location, even with GPS on
    /// (e.g. planning from home while at work). "Use my current location" turns it off.
    private(set) var prefersManualPlace: Bool
    /// An area searched on the Map (e.g. "Hawar Islands"); the Map shows results around it until cleared.
    private(set) var searchedArea: Place?
    /// True once the explorer answered our "Allow PearlHunt to use your location?" card.
    private(set) var hasAnsweredPrompt: Bool
    /// Changes every time the origin moves, so views can react with `onChange`.
    private(set) var revision = 0

    private var announced: CLLocation?
    private let manager = CLLocationManager()
    private let defaults = UserDefaults.standard
    private let placeKey = "discovery.manualPlace"
    private let answeredKey = "discovery.answeredLocationPrompt"
    private let prefersManualKey = "discovery.prefersManualPlace"

    override init() {
        authorization = manager.authorizationStatus
        hasAnsweredPrompt = defaults.bool(forKey: answeredKey)
        manualPlace = defaults.data(forKey: placeKey).flatMap { try? JSONDecoder().decode(Place.self, from: $0) }
        prefersManualPlace = defaults.bool(forKey: prefersManualKey)
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        if isAuthorized { manager.startUpdatingLocation() }
    }

    var isAuthorized: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }

    var isDenied: Bool {
        authorization == .denied || authorization == .restricted
    }

    /// Where the explorer is: the area they picked by hand if they chose one, otherwise GPS,
    /// otherwise the manual area.
    var userCoordinate: CLLocationCoordinate2D? {
        if prefersManualPlace, let manualPlace { return manualPlace.coordinate }
        return (isAuthorized ? current : nil) ?? manualPlace?.coordinate
    }

    /// True when the blue GPS dot is the point distances are measured from.
    var usesGPS: Bool {
        isAuthorized && !(prefersManualPlace && manualPlace != nil)
    }

    /// The point every "X km away" is measured from: where the explorer is (GPS or their set area),
    /// so Discover, the Map and Activity Detail always agree. A searched area only counts when
    /// there's no location at all.
    var origin: CLLocationCoordinate2D? {
        userCoordinate ?? searchedArea?.coordinate
    }

    func setSearchedArea(_ place: Place?) {
        searchedArea = place
        revision += 1
    }

    /// Shows the system permission prompt.
    func requestPermission() {
        markPromptAnswered()
        manager.requestWhenInUseAuthorization()
    }

    func markPromptAnswered() {
        hasAnsweredPrompt = true
        defaults.set(true, forKey: answeredKey)
    }

    func setManualPlace(_ place: Place) {
        manualPlace = place
        if let data = try? JSONEncoder().encode(place) { defaults.set(data, forKey: placeKey) }
        prefersManualPlace = true
        defaults.set(true, forKey: prefersManualKey)
        revision += 1
    }

    /// Goes back to GPS after the explorer had picked an area by hand.
    func useCurrentLocation() {
        prefersManualPlace = false
        defaults.set(false, forKey: prefersManualKey)
        revision += 1
    }

    private func update(authorization status: CLAuthorizationStatus) {
        authorization = status
        if isAuthorized { manager.startUpdatingLocation() }
        revision += 1
    }

    private func update(location: CLLocation) {
        current = location.coordinate
        // Only announce a change when the explorer moved 100 m+ from the last announced point,
        // so small GPS steps still add up instead of leaving distances on an old position.
        if announced.map({ $0.distance(from: location) > 100 }) ?? true {
            announced = location
            revision += 1
        }
    }
}

extension ExplorerLocation: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in self.update(authorization: status) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in self.update(location: location) }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

/// Suggests places in Bahrain while the explorer types an area name.
@MainActor
@Observable
final class PlaceSuggestions: NSObject, MKLocalSearchCompleterDelegate {
    struct Suggestion: Identifiable {
        let id = UUID()
        let title: String
        let subtitle: String
        let place: ExplorerLocation.Place
    }

    private(set) var results: [Suggestion] = []
    private var lookup: Task<Void, Never>?
    private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
        completer.region = MKCoordinateRegion(center: .bahrain, span: MKCoordinateSpan(latitudeDelta: 0.7, longitudeDelta: 0.7))
        completer.regionPriority = .required      // only places in Bahrain
    }

    func update(query: String) {
        if query.trimmingCharacters(in: .whitespaces).isEmpty {
            lookup?.cancel()
            results = []
        } else {
            completer.queryFragment = query
        }
    }

    /// MapKit can still suggest places abroad (e.g. "Saarland, Germany"), so each suggestion
    /// is looked up and only the ones inside Bahrain are kept.
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let found = Array(completer.results.prefix(8))
        Task { @MainActor in
            self.lookup?.cancel()
            self.lookup = Task {
                var kept: [Suggestion] = []
                for completion in found {
                    guard !Task.isCancelled else { return }
                    if let place = await Self.resolve(completion), Self.isInBahrain(place.coordinate) {
                        kept.append(Suggestion(title: completion.title, subtitle: completion.subtitle, place: place))
                    }
                }
                guard !Task.isCancelled else { return }
                self.results = Array(kept.prefix(6))
            }
        }
    }

    static func isInBahrain(_ coordinate: CLLocationCoordinate2D) -> Bool {
        (25.5...26.4).contains(coordinate.latitude) && (50.3...50.9).contains(coordinate.longitude)
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {}

    /// Finds the coordinate of a picked suggestion.
    static func resolve(_ completion: MKLocalSearchCompletion) async -> ExplorerLocation.Place? {
        let request = MKLocalSearch.Request(completion: completion)
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
        let coordinate = item.location.coordinate
        return ExplorerLocation.Place(name: completion.title, latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    /// Finds an area typed into the Map's search field, e.g. "Hawar Islands".
    static func search(_ text: String) async -> ExplorerLocation.Place? {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = text + ", Bahrain"
        request.region = MKCoordinateRegion(center: .bahrain, span: MKCoordinateSpan(latitudeDelta: 0.8, longitudeDelta: 0.8))
        request.regionPriority = .required
        guard let item = try? await MKLocalSearch(request: request).start().mapItems.first else { return nil }
        let coordinate = item.location.coordinate
        return ExplorerLocation.Place(name: item.name ?? text, latitude: coordinate.latitude, longitude: coordinate.longitude)
    }
}
