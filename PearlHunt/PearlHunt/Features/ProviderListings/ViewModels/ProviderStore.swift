import Foundation
import Observation
import FirebaseFirestore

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

    /// Set when the provider taps "See reviews & reply" on a listing; `ProviderTabs` then
    /// opens the Reviews tab (F7) on that listing and clears it.
    var reviewsRequestListingId: String?

    /// A short message when the admin (F9) approves or rejects one of the provider's listings
    /// while the app is open, e.g. "Kids Clay Camp was approved".
    var statusNotice: StatusNotice?

    struct StatusNotice: Equatable {
        let listingId: String
        let approved: Bool
        let text: String
    }

    @ObservationIgnored private var listingsListener: ListenerRegistration?

    private(set) var providerId = ""
    private(set) var providerName = ""

    private let listingService = ListingService()
    private let slotService = SlotService()

    // MARK: Derived values

    /// Listings shown on the dashboard (archived ones are listed separately).
    var visibleListings: [Listing] {
        listings.filter { $0.status != .archived }
    }

    /// Archived listings, shown at the bottom of the dashboard so they can be restored.
    var archivedListings: [Listing] {
        listings.filter { $0.status == .archived }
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
            await applyLiveRatings()
            listenForStatusChanges(providerId: uid)
            isUsingSampleData = false
            errorMessage = nil
        } catch {
            useSampleData()
            errorMessage = "Couldn't reach PearlHunt right now, so sample data is shown."
        }
    }

    // MARK: Admin decisions (F9)

    /// Starts listening to this provider's listings. When a Pending listing becomes Approved or
    /// Rejected, the dashboard updates its tag and shows a notice without pulling to refresh.
    private func listenForStatusChanges(providerId: String) {
        listingsListener?.remove()
        listingsListener = listingService.listenToListings(providerId: providerId) { [weak self] fetched in
            self?.merge(fetched)
        }
    }

    /// Takes the latest listings from Firestore but keeps the live ratings already worked out.
    private func merge(_ fetched: [Listing]) {
        guard !isUsingSampleData, hasLoaded else { return }
        var notice: StatusNotice?
        let merged = fetched.map { latest -> Listing in
            guard let current = listings.first(where: { $0.id == latest.id }) else { return latest }
            var updated = latest
            updated.rating = current.rating
            updated.reviewCount = current.reviewCount
            if current.status == .pending, let id = latest.id {
                switch latest.status {
                case .approved:
                    notice = StatusNotice(listingId: id, approved: true,
                                          text: "\(latest.title) was approved. Explorers can now find and book it.")
                case .rejected:
                    let reason = latest.adminNote.map { " Reason: \($0)" } ?? ""
                    notice = StatusNotice(listingId: id, approved: false,
                                          text: "\(latest.title) needs changes before it can go live.\(reason)")
                default:
                    break
                }
            }
            return updated
        }
        listings = merged
        if let notice {
            statusNotice = notice
            if notice.approved {
                Task { await applyLiveRatings() }
            }
        }
    }

    // MARK: Ratings (F7)

    /// Shows the real rating from each listing's F7 reviews instead of the saved number.
    func applyLiveRatings() async {
        guard !isUsingSampleData else { return }
        let ids = listings.filter { $0.status == .approved }.compactMap(\.id)
        let ratings = await DiscoveryService().fetchRatings(listingIds: ids)
        for index in listings.indices {
            if let id = listings[index].id, let live = ratings[id] {
                listings[index].apply(live)
            }
        }
    }

    /// Opens the Reviews tab on this listing so the provider can read and reply.
    func openReviews(for listing: Listing) {
        reviewsRequestListingId = listing.id
    }

    // MARK: Listings

    /// Saves a new Pending listing and its time slots. It then waits in the admin queue (F10).
    // MARK: New listing draft

    @ObservationIgnored private var draft: NewListingViewModel?

    /// The half-filled New listing form, kept until it's sent so leaving the screen doesn't lose it.
    func newListingDraft() -> NewListingViewModel {
        if let draft { return draft }
        let fresh = NewListingViewModel()
        draft = fresh
        return fresh
    }

    func clearNewListingDraft() {
        draft = nil
    }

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
        // The Firestore listener may already have delivered the new listing and slots while they
        // were being saved, so only add the ones that aren't there yet (otherwise they show twice).
        if !listings.contains(where: { $0.id == saved.id }) { listings.insert(saved, at: 0) }
        let knownSlotIds = Set(slots.compactMap(\.id))
        let newSlots = linked.filter { slot in slot.id.map { !knownSlotIds.contains($0) } ?? true }
        slots = (slots + newSlots).sorted { $0.startDate < $1.startDate }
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

    /// Brings an archived listing back. Providers can't approve their own listings, so it goes
    /// to the admin queue as Pending, like a resubmission.
    func restore(_ listing: Listing) async throws {
        try await resubmit(listing)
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

    // MARK: Sessions

    func slot(id: String) -> ListingSlot? {
        slots.first { $0.id == id }
    }

    /// Active bookings (confirmed or attended) for a session.
    func bookings(forSlot slotId: String) -> [SlotBooking] {
        (bookingsBySlot[slotId] ?? []).filter(\.isActive)
    }

    func requests(forSlot slotId: String) -> [SlotBookingRequest] {
        (requestsBySlot[slotId] ?? []).filter { $0.status == .pending }
    }

    /// Fetches the bookings and requests for one session.
    func loadSessionDetails(slotId: String) async {
        guard !isUsingSampleData else { return }
        do {
            bookingsBySlot[slotId] = try await slotService.fetchBookings(slotId: slotId)
            requestsBySlot[slotId] = try await slotService.fetchPendingRequests(slotId: slotId)
        } catch {
            errorMessage = "Couldn't load this session's bookings. \(error.localizedDescription)"
        }
    }

    /// Ticks an explorer off as attended (or undoes it).
    /// The checkbox updates straight away and is put back if saving fails.
    func setAttended(_ booking: SlotBooking, _ attended: Bool) async throws {
        guard let id = booking.id else { return }
        updateBooking(id: id, slotId: booking.slotId) { $0.status = attended ? "attended" : "confirmed" }
        guard !isUsingSampleData else { return }
        do {
            try await slotService.setAttended(bookingId: id, attended)
        } catch {
            updateBooking(id: id, slotId: booking.slotId) { $0.status = attended ? "confirmed" : "attended" }
            throw error
        }
    }

    /// Accepts a booking request: creates a confirmed booking and takes the spots from the session.
    func accept(_ request: SlotBookingRequest) async throws {
        guard let slot = slot(id: request.slotId), let listing = listing(id: slot.activityId) else { return }
        guard slot.spotsLeft >= request.people else { throw ProviderStoreError.notEnoughSpots }

        var booking = SlotBooking(
            id: nil, reference: "PH-\(Int.random(in: 10_000...99_999))",
            activityId: listing.id ?? "", activityTitle: listing.title, activityCategory: listing.category,
            providerName: listing.providerName, location: listing.locationName,
            userId: request.userId, userName: request.userName, slotId: request.slotId,
            startDate: slot.startDate, endDate: slot.endDate, people: request.people,
            totalPrice: listing.pricePerPerson * Double(request.people),
            status: "confirmed", paymentMethod: "payAtVenue", waitlistPosition: nil,
            createdAt: .now, moveResponse: nil
        )
        if isUsingSampleData {
            booking.id = UUID().uuidString
        } else {
            booking = try await slotService.acceptRequest(request, booking: booking)
        }
        bookingsBySlot[request.slotId, default: []].append(booking)
        removeRequest(request)
        if let index = slots.firstIndex(where: { $0.id == request.slotId }) {
            slots[index].bookedCount += request.people
        }
    }

    func decline(_ request: SlotBookingRequest) async throws {
        if !isUsingSampleData {
            try await slotService.declineRequest(request)
        }
        removeRequest(request)
    }

    /// Moves a session to a new start time (keeping its length). Booked explorers are asked to confirm.
    func move(_ slot: ListingSlot, to newStart: Date) async throws {
        guard let slotId = slot.id, let index = slots.firstIndex(where: { $0.id == slotId }) else { return }
        let newEnd = newStart.addingTimeInterval(slot.endDate.timeIntervalSince(slot.startDate))
        let affected = bookings(forSlot: slotId)

        if !isUsingSampleData {
            try await slotService.moveSlot(slot, to: newStart, end: newEnd, bookingIds: affected.compactMap(\.id))
        }
        slots[index].startDate = newStart
        slots[index].endDate = newEnd
        for booking in affected {
            guard let id = booking.id else { continue }
            updateBooking(id: id, slotId: slotId) {
                $0.startDate = newStart
                $0.endDate = newEnd
                $0.moveResponse = .waiting
            }
        }
        slots.sort { $0.startDate < $1.startDate }
    }

    /// Adds a time slot to an existing listing. With `repeatWeekly`, the same slot is also
    /// added on the same weekday for the next seven weeks.
    func addSlot(_ draft: SlotDraft, to listing: Listing, repeatWeekly: Bool) async throws {
        guard let listingId = listing.id else { return }
        let existing = slots.filter { $0.activityId == listingId }
        let overlaps = { (start: Date, end: Date) in
            existing.contains { $0.startDate < end && start < $0.endDate }
        }
        guard !overlaps(draft.start, draft.end) else { throw ProviderStoreError.slotClash }

        let weeks = repeatWeekly ? 8 : 1
        let calendar = Calendar.current
        var newSlots: [ListingSlot] = (0..<weeks).compactMap { week in
            guard let start = calendar.date(byAdding: .weekOfYear, value: week, to: draft.start),
                  let end = calendar.date(byAdding: .weekOfYear, value: week, to: draft.end),
                  !overlaps(start, end) else { return nil }   // repeats skip weeks that already have a session then
            return ListingSlot(id: nil, activityId: listingId, activityTitle: listing.title, providerId: providerId,
                               startDate: start, endDate: end, capacity: draft.capacity,
                               bookedCount: 0, waitlistCount: 0)
        }
        if isUsingSampleData {
            for index in newSlots.indices { newSlots[index].id = UUID().uuidString }
        } else {
            newSlots = try await slotService.addSlots(newSlots)
        }
        slots = (slots + newSlots).sorted { $0.startDate < $1.startDate }
    }

    /// Removes a session. Only allowed while nobody has booked it.
    func deleteSlot(_ slot: ListingSlot) async throws {
        guard let id = slot.id, slot.bookedCount == 0 else { return }
        if !isUsingSampleData {
            try await slotService.deleteSlot(id: id)
        }
        slots.removeAll { $0.id == id }
    }

    /// Checks an explorer in from their booking QR code (which holds the booking reference).
    /// Returns the booking, or nil when the code doesn't belong to this session.
    func checkIn(reference: String, slotId: String) async throws -> SlotBooking? {
        let code = reference.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard var booking = bookings(forSlot: slotId).first(where: { $0.reference.uppercased() == code }) else {
            return nil
        }
        if !booking.isAttended {
            try await setAttended(booking, true)
            booking.status = "attended"
        }
        return booking
    }

    private func updateBooking(id: String, slotId: String, _ change: (inout SlotBooking) -> Void) {
        guard let index = bookingsBySlot[slotId]?.firstIndex(where: { $0.id == id }) else { return }
        change(&bookingsBySlot[slotId]![index])
    }

    private func removeRequest(_ request: SlotBookingRequest) {
        requestsBySlot[request.slotId]?.removeAll { $0.id == request.id }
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

enum ProviderStoreError: LocalizedError {
    case notEnoughSpots
    case slotClash

    var errorDescription: String? {
        switch self {
        case .notEnoughSpots: "There aren't enough spots left in this session."
        case .slotClash: "This time overlaps another session of the same listing."
        }
    }
}
