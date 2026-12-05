import SwiftUI

/// The categories a listing can belong to. Stored in Firestore as the display name
/// (e.g. "Arts & crafts") so other features can read it as a plain string.
nonisolated enum ActivityCategory: String, Codable, CaseIterable, Identifiable {
    case pottery = "Pottery"
    case painting = "Painting"
    case calligraphy = "Calligraphy"
    case artsAndCrafts = "Arts & crafts"
    case cooking = "Cooking"
    case waterSports = "Water sports"
    case kayaking = "Kayaking"
    case outdoors = "Outdoors"

    var id: String { rawValue }

    /// SF Symbol shown on the listing thumbnail.
    var symbol: String {
        switch self {
        case .pottery: "cup.and.saucer.fill"
        case .painting: "paintpalette.fill"
        case .calligraphy: "pencil.tip"
        case .artsAndCrafts: "scissors"
        case .cooking: "fork.knife"
        case .waterSports, .kayaking: "water.waves"
        case .outdoors: "tent.fill"
        }
    }

    /// Gradient colors (top, bottom) and icon color for the thumbnail, matching the Figma cards.
    var palette: (top: UInt32, bottom: UInt32, ink: UInt32) {
        switch self {
        case .pottery: (0xF3D9C7, 0xE2A988, 0x8C4A2F)
        case .painting: (0xF7D6DE, 0xE89AAE, 0x9E0B22)
        case .calligraphy: (0xEAE4DA, 0xC9BBA6, 0x5E5550)
        case .artsAndCrafts: (0xE6DFF5, 0xB5A6E2, 0x4B3C8C)
        case .cooking: (0xFBE6BF, 0xF0B65E, 0x8A4F00)
        case .waterSports, .kayaking: (0xD3ECE9, 0x86C5BE, 0x1F6F6B)
        case .outdoors: (0xDFEBD3, 0xA6C78B, 0x3F6B2A)
        }
    }

    /// Finds the category for a stored string, falling back to Arts & crafts.
    static func from(_ name: String) -> ActivityCategory {
        ActivityCategory(rawValue: name) ?? .artsAndCrafts
    }
}
