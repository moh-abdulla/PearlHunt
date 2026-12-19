import Foundation
import CoreLocation

/// Explorer-facing helpers on a provider's listing (F1).
extension Listing {
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    /// The area part of the location, e.g. "A'Ali" from "Clay Studio, A'Ali".
    var area: String {
        locationName.split(separator: ",").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? locationName
    }

    var level: DifficultyLevel {
        DifficultyLevel(rawValue: difficulty ?? "") ?? .beginner
    }

    var durationText: String {
        let minutes = durationMinutes ?? 120
        if minutes % 60 == 0 { return minutes == 60 ? "1 hour" : "\(minutes / 60) hours" }
        return "\(minutes / 60)h \(minutes % 60)m"
    }

    var settingKind: ActivitySetting {
        ActivitySetting(rawValue: setting ?? "") ?? .indoor
    }

    /// Straight-line distance in kilometres from a point.
    func distance(from point: CLLocationCoordinate2D) -> Double {
        let here = CLLocation(latitude: point.latitude, longitude: point.longitude)
        return CLLocation(latitude: latitude, longitude: longitude).distance(from: here) / 1000
    }
}

enum DifficultyLevel: String, CaseIterable, Codable, Identifiable {
    case beginner = "Beginner"
    case intermediate = "Intermediate"
    case advanced = "Advanced"

    var id: String { rawValue }
}

enum ActivitySetting: String, CaseIterable, Codable, Identifiable {
    case indoor = "Indoor"
    case outdoor = "Outdoor"
    case familyFriendly = "Family friendly"

    var id: String { rawValue }
}

/// "0.8 km", "12 km"
func distanceText(_ kilometres: Double) -> String {
    kilometres < 10
        ? kilometres.formatted(.number.precision(.fractionLength(1))) + " km"
        : kilometres.formatted(.number.precision(.fractionLength(0))) + " km"
}
