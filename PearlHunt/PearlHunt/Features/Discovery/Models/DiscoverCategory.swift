import Foundation

/// The category chips Explorers filter by. Broad chips (Arts & crafts, Water sports)
/// include several listing categories.
enum DiscoverCategory: String, CaseIterable, Identifiable, Codable {
    case pottery = "Pottery"
    case kayaking = "Kayaking"
    case cooking = "Cooking"
    case artsAndCrafts = "Arts & crafts"
    case waterSports = "Water sports"
    case calligraphy = "Calligraphy"
    case painting = "Painting"
    case outdoors = "Outdoors"

    var id: String { rawValue }

    /// The listing categories that belong to this chip.
    var members: Set<ActivityCategory> {
        switch self {
        case .pottery: [.pottery]
        case .kayaking: [.kayaking]
        case .cooking: [.cooking]
        case .artsAndCrafts: [.artsAndCrafts, .pottery, .painting, .calligraphy]
        case .waterSports: [.waterSports, .kayaking]
        case .calligraphy: [.calligraphy]
        case .painting: [.painting]
        case .outdoors: [.outdoors]
        }
    }

    /// The category used for this chip's icon and colors.
    var representative: ActivityCategory {
        switch self {
        case .pottery: .pottery
        case .kayaking, .waterSports: .kayaking
        case .cooking: .cooking
        case .artsAndCrafts: .artsAndCrafts
        case .calligraphy: .calligraphy
        case .painting: .painting
        case .outdoors: .outdoors
        }
    }

    func matches(_ listing: Listing) -> Bool {
        members.contains(listing.categoryKind)
    }

    /// The chips shown on the Map, as in the Figma.
    static let mapChips: [DiscoverCategory] = [.waterSports, .artsAndCrafts, .cooking, .pottery, .outdoors]
}
