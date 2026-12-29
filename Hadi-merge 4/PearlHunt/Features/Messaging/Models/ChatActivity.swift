import Foundation

/// A short copy of an activity (a Listing from F2) that can live inside chats:
/// the card at the top of a provider chat, and activity cards shared with "Send to…".
/// After merging with main, make one from a Listing with `ChatActivity(listing:)`
/// (see AddAfterMerge/ChatActivity+Listing.swift).
nonisolated struct ChatActivity: Codable, Hashable, Sendable, Identifiable {
    var id: String              // the listing id
    var title: String
    var providerId: String
    var providerName: String
    var priceText: String       // e.g. "BHD 15"
    var locationName: String    // e.g. "Tubli Bay"
    var rating: Double?
    var photoURL: String?

    /// "Tubli Bay · BHD 20 · ★ 4.8"
    var detailLine: String {
        var parts = [locationName, priceText].filter { !$0.isEmpty }
        if let rating, rating > 0 {
            parts.append("★ " + rating.formatted(.number.precision(.fractionLength(1))))
        }
        return parts.joined(separator: " · ")
    }
}

/// Basic info about a community event (F10), for its group chat.
nonisolated struct ChatEventInfo: Codable, Hashable, Sendable {
    var eventId: String
    var title: String           // e.g. "Beach Clean-up · Karbabad"
}

/// The host's pinned message at the top of an event chat.
nonisolated struct ChatAnnouncement: Codable, Hashable, Sendable {
    var messageId: String
    var text: String
    var senderName: String
    var pinnedAt: Date
}

/// Sample data for trying the new chats before the merge (DEBUG test rows only).
nonisolated enum ChatSamples {
    static func activity(providerId: String, providerName: String) -> ChatActivity {
        ChatActivity(id: "sample-pottery-\(providerId)",
                     title: "Pottery for Beginners",
                     providerId: providerId,
                     providerName: providerName,
                     priceText: "BHD 15",
                     locationName: "A'Ali",
                     rating: 4.8,
                     photoURL: nil)
    }

    static let shareActivity = ChatActivity(id: "sample-kayak",
                                            title: "Sunset Kayak Tour",
                                            providerId: "sample-provider",
                                            providerName: "Bahrain Kayak Co.",
                                            priceText: "BHD 20",
                                            locationName: "Tubli Bay",
                                            rating: 4.8,
                                            photoURL: nil)

    static func event(hostId: String) -> ChatEventInfo {
        ChatEventInfo(eventId: "sample-cleanup-\(hostId)", title: "Beach Clean-up · Karbabad")
    }
}
