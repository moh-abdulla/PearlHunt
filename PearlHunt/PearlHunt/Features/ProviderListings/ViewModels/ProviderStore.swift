import Foundation
import Observation

/// Shared state for every Provider tab (Dashboard, Calendar and the screens they open):
/// the provider's listings, their time slots, and the bookings and requests for each slot.
/// Created once in `ProviderTabs` and read with `@Environment(ProviderStore.self)`.
///
/// Data comes from Firestore. A brand-new provider account is filled with sample data once,
/// and if Firestore can't be reached the store falls back to local sample data so the app
/// can still be demonstrated (changes are then kept in memory only).
@MainActor
@Observable
final class ProviderStore {
    private(set) var listings: [Listing] = []
    private(set) var slots: [ListingSlot] = []
    private(set) var bookingsBySlot: [String: [SlotBooking]] = [:]
    private(set) var requestsBySlot: [String: [SlotBookingRequest]] = [:]

    private(set) var isLoading = false
    private(set) var hasLoaded = false
    private(set) var isUsingSampleData = false
    var errorMessage: String?

    private(set) var providerId = ""
    private(set) var providerName = ""

    private let listingService = ListingService()
    private let slotService = SlotService()

    // MARK: Derived values

    /// Listings shown on the dashboard (archived ones are hidden).
    var visibleListings: [Listing] {
        listings.filter { $0.status != .archived }
    }

    /// Total people booked into slots that run this week (Monday to Sunday).
    var bookingsThisWeek: Int {
        let week = ProviderDateFormat.week(containing: .now)
        return slots.filter { week.contains($0.startDate) }.reduce(0) { $0 + $1.bookedCount }
    }

    func listing(id: String) -> Listing? {
        listings.first { $0.id == id }
    }

    // MARK: Loading

    /// Loads the provider's listings and slots. Safe to call again for pull-to-refresh.
    func load(for user: AppUser?) async {
        let uid = user?.id ?? "preview-provider"
        providerId = uid
        providerName = (user?.fullName).flatMap { $0.isEmpty ? nil : $0 } ?? "Clay Studio Bahrain"

        guard user?.id != nil else {
            useSampleData()
            return
        }

        isLoading = true
        defer {
            isLoading = false
            hasLoaded = true
        }

        do {
            var fetched = try await listingService.fetchListings(providerId: uid)
            let seedKey = "providerSampleSeeded.\(uid)"
            if fetched.isEmpty && !UserDefaults.standard.bool(forKey: seedKey) {
                // First time this provider opens the app: give them sample data to work with.
                let sample = ProviderSampleData.make(providerId: uid, providerName: providerName)
                try await slotService.seed(listings: sample.listings, slots: sample.slots,
                                           bookings: sample.bookings, requests: sample.requests)
                UserDefaults.standard.set(true, forKey: seedKey)
                fetched = sample.listings
            }
            listings = fetched
            slots = try await slotService.fetchSlots(providerId: uid)
            isUsingSampleData = false
            errorMessage = nil
        } catch {
            useSampleData()
            errorMessage = "Couldn't reach PearlHunt right now, so sample data is shown."
        }
    }

    // MARK: Listings

    /// Saves a new Pending listing and its time slots. It then waits in the admin queue (F10).
    func submitNewListing(_ listing: Listing, slots newSlots: [ListingSlot]) async throws {
        var saved = listing
        if isUsingSampleData {
            saved.id = UUID().uuidString
        } else {
            saved = try await listingService.createListing(listing)
        }
        let listingId = saved.id ?? ""
        var linked = newSlots.map { slot in
            var copy = slot
            copy.activityId = listingId
            return copy
        }
        if isUsingSampleData {
            for index in linked.indices { linked[index].id = UUID().uuidString }
        } else {
            linked = try await slotService.addSlots(linked)
        }
        listings.insert(saved, at: 0)
        slots = (slots + linked).sorted { $0.startDate < $1.startDate }
    }

    /// Saves edits to a listing. Changing the title, price or photos of a live listing sends it
    /// back to the admin for a re-check (status Pending). Existing bookings keep their price.
    /// `fixItemId` marks the admin's fix-it item as done when the edit was opened from it.
    func saveEdits(_ edited: Listing, fixItemId: String? = nil) async throws {
        guard let index = listings.firstIndex(where: { $0.id == edited.id }) else { return }
        let original = listings[index]
        var updated = edited

        if let fixItemId, let itemIndex = updated.fixItems?.firstIndex(where: { $0.id == fixItemId }) {
            updated.fixItems?[itemIndex].isDone = true
        }
        let needsRecheck = original.title != updated.title
            || original.pricePerPerson != updated.pricePerPerson
            || original.photoURLs != updated.photoURLs
        if original.status == .approved && needsRecheck {
            updated.status = .pending
            updated.submittedAt = .now
        }

        if !isUsingSampleData {
            try await listingService.updateListing(updated)
            if original.title != updated.title, let id = updated.id {
                try await slotService.renameSlots(activityId: id, to: updated.title)
            }
        }
        listings[index] = updated
        if original.title != updated.title {
            for slotIndex in slots.indices where slots[slotIndex].activityId == updated.id {
                slots[slotIndex].activityTitle = updated.title
            }
        }
    }

    /// Hides a listing from Explorers. Existing bookings stay active.
    func archive(_ listing: Listing) async throws {
        try await setStatus(.archived, for: listing)
    }

    /// Sends a rejected listing back to the admin queue after it was fixed.
    func resubmit(_ listing: Listing) async throws {
        try await setStatus(.pending, for: listing)
        if let index = listings.firstIndex(where: { $0.id == listing.id }) {
            listings[index].submittedAt = .now
        }
    }

    private func setStatus(_ status: ListingStatus, for listing: Listing) async throws {
        guard let id = listing.id, let index = listings.firstIndex(where: { $0.id == id }) else { return }
        if !isUsingSampleData {
            try await listingService.updateStatus(listingId: id, to: status)
        }
        listings[index].status = status
    }

    private func useSampleData() {
        let sample = ProviderSampleData.make(providerId: providerId, providerName: providerName)
        listings = sample.listings
        slots = sample.slots
        bookingsBySlot = Dictionary(grouping: sample.bookings, by: \.slotId)
        requestsBySlot = Dictionary(grouping: sample.requests, by: \.slotId)
        isUsingSampleData = true
        hasLoaded = true
    }
}
