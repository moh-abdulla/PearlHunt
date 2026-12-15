import Foundation

/// The four kinds of PearlHunt accounts. Stored in Firestore as the raw string.
/// The role decides which tab bar the user sees.
nonisolated enum UserRole: String, Codable, CaseIterable, Identifiable {
    case explorer
    case provider
    case host
    case admin

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .explorer: "Explorer"
        case .provider: "Activity provider"
        case .host: "Community host"
        case .admin: "Admin"
        }
    }
}
