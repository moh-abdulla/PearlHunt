import Foundation

// Connects F6 Messaging to F2's `Listing` (Models/Listing.swift) and F1's `Listing.area`.

extension ChatActivity {
    /// Make a chat-friendly copy of a listing, e.g.
    /// `MessageProviderButton(activity: ChatActivity(listing: listing))`
    init(listing: Listing) {
        self.init(
            id: listing.id ?? "",
            title: listing.title,
            providerId: listing.providerId,
            providerName: listing.providerName,
            priceText: listing.priceText,
            locationName: listing.area,
            rating: listing.reviewCount > 0 ? listing.rating : nil,
            photoURL: listing.photoURLs.first
        )
    }
}
