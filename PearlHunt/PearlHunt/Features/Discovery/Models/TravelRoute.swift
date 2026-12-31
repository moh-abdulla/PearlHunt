import Foundation
import MapKit

/// A route between two points for Directions and Plan a day out.
/// Apple Maps doesn't offer turn-by-turn routing everywhere (it returns "Directions Not
/// Available" for Bahrain), so when MapKit has no route we fall back to an estimate:
/// a straight line, road distance ≈ 1.3 × straight-line distance, at typical speeds.
struct TravelRoute {
    struct Step {
        let instruction: String
        let distance: Double            // metres
    }

    let coordinates: [CLLocationCoordinate2D]
    let distance: Double                // metres
    let travelTime: TimeInterval
    let name: String
    let steps: [Step]
    /// True when this is our estimate rather than a real MapKit route.
    let isEstimate: Bool

    var minutes: Int { max(1, Int((travelTime / 60).rounded())) }

    /// "14 min" or "2 h 10 min".
    var durationText: String {
        minutes < 60 ? "\(minutes) min" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// Tries MapKit first, then falls back to an estimate.
    static func find(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D,
                     transport: MKDirectionsTransportType = .automobile, destinationName: String = "") async -> TravelRoute {
        let request = MKDirections.Request()
        request.source = MKMapItem(location: CLLocation(latitude: start.latitude, longitude: start.longitude), address: nil)
        request.destination = MKMapItem(location: CLLocation(latitude: end.latitude, longitude: end.longitude), address: nil)
        request.transportType = transport
        if let route = try? await MKDirections(request: request).calculate().routes.first {
            return TravelRoute(route: route)
        }
        return estimate(from: start, to: end, transport: transport, destinationName: destinationName)
    }

    private init(coordinates: [CLLocationCoordinate2D], distance: Double, travelTime: TimeInterval,
                 name: String, steps: [Step], isEstimate: Bool) {
        self.coordinates = coordinates
        self.distance = distance
        self.travelTime = travelTime
        self.name = name
        self.steps = steps
        self.isEstimate = isEstimate
    }

    private init(route: MKRoute) {
        let points = route.polyline.points()
        coordinates = (0..<route.polyline.pointCount).map { points[$0].coordinate }
        distance = route.distance
        travelTime = route.expectedTravelTime
        name = route.name
        steps = route.steps.filter { !$0.instructions.isEmpty }.map { Step(instruction: $0.instructions, distance: $0.distance) }
        isEstimate = false
    }

    static func estimate(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D,
                         transport: MKDirectionsTransportType, destinationName: String) -> TravelRoute {
        let straight = CLLocation(latitude: start.latitude, longitude: start.longitude)
            .distance(from: CLLocation(latitude: end.latitude, longitude: end.longitude))
        let road = straight * 1.3
        let speed: Double = transport == .walking ? 5 : 40         // km/h
        let time = road / 1000 / speed * 3600
        let heading = compassDirection(from: start, to: end)
        let place = destinationName.isEmpty ? "your destination" : destinationName
        // The last step is just the final stretch to the door, not a big share of the trip.
        let lastStretch = min(200, road * 0.1)
        return TravelRoute(
            coordinates: [start, end], distance: road, travelTime: time, name: "",
            steps: [
                Step(instruction: "Head \(heading) towards \(place)", distance: road - lastStretch),
                Step(instruction: "Arrive at \(place)", distance: lastStretch)
            ],
            isEstimate: true
        )
    }

    /// "north", "south-west", …
    private static func compassDirection(from start: CLLocationCoordinate2D, to end: CLLocationCoordinate2D) -> String {
        let dLon = (end.longitude - start.longitude) * .pi / 180
        let lat1 = start.latitude * .pi / 180
        let lat2 = end.latitude * .pi / 180
        let y = sin(dLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(dLon)
        let bearing = (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
        let names = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
        return names[Int((bearing + 22.5) / 45) % 8]
    }
}
