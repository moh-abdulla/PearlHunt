import Foundation
import Observation
import FirebaseFirestore

/// F15 · Activity Waitlist & Rescheduling — Jassim Thamer
/// The explorer's bookings and waitlist entries, shared by My Bookings, Booking details,
/// Reschedule, the slot picker and the spot offer screen.
/// Created once in `ExplorerTabs` and read with `@Environment(WaitlistStore.self)`.
@MainActor
@Observable
final class WaitlistStore {
    enum Phase: Equatable {
        case idle, loading, loaded, failed
    }

    private(set) var phase: Phase = .idle
    private(set) var bookings: [SlotBooking] = []
    private(set) var entries: [WaitlistEntry] = []
    /// Place in line for each active entry id (1 = next to be offered).
    private(set) var positions: [String: Int] = [:]
    /// A short message shown at the bottom of My Bookings after an action.
    var toast: String?

    private(set) var uid: String?
    private var userName = "Explorer"
    private let service = WaitlistService()
    private let notifier = WaitlistNotifier.shared
    @ObservationIgnored private var listener: ListenerRegistration?

    // MARK: Loading

    func start(for user: AppUser?) async {
        guard let id = user?.id else { return }
        let isNewUser = uid != id
        uid = id
        userName = user?.fullName.isEmpty == false ? user?.fullName ?? userName : userName
        if isNewUser {
            listener?.remove()
            listener = service.listenToEntries(userId: id) { [weak self] entries in
                Task { @MainActor in self?.receive(entries) }
            }
            await notifier.requestPermission()
        }
        await load()
    }

    func load() async {
        guard let uid else { return }
        if phase != .loaded { phase = .loading }
        do {
            var loadedBookings = try await service.fetchBookings(userId: uid)
            var loadedEntries = try await service.fetchEntries(userId: uid)
            if loadedBookings.isEmpty && loadedEntries.isEmpty {
                try await service.seed(WaitlistSampleData.make(uid: uid, userName: userName))
                loadedBookings = try await service.fetchBookings(userId: uid)
                loadedEntries = try await service.fetchEntries(userId: uid)
            }
            bookings = loadedBookings
            entries = loadedEntries
            await expireOldOffers()
            await refreshPositions()
            phase = .loaded
        } catch {
            if bookings.isEmpty && entries.isEmpty { phase = .failed }
        }
    }

    /// Called by the Firestore listener. Posts the "Spot available" notification for new offers.
    private func receive(_ latest: [WaitlistEntry]) {
        for entry in latest where entry.hasLiveOffer {
            let wasOffered = entries.first { $0.id == entry.id }?.status == .offered
            if !wasOffered {
                notifier.notifySpotAvailable(entry, delay: 3)
            }
        }
        entries = latest.sorted { $0.startDate < $1.startDate }
        Task { await refreshPositions() }
    }

    /// Offers aren't timed on a server, so an offer older than 15 minutes is closed the next time
    /// the app looks at it, and the spot moves on to the next person.
    private func expireOldOffers() async {
        for entry in entries where entry.status == .offered && !entry.hasLiveOffer {
            try? await service.close(entry, as: .expired)
            replace(entry, status: .expired)
        }
    }

    private func refreshPositions() async {
        var result: [String: Int] = [:]
        for entry in activeEntries {
            guard let id = entry.id, let queue = try? await service.fetchQueue(slotId: entry.slotId) else { continue }
            if let index = queue.firstIndex(where: { $0.id == id }) { result[id] = index + 1 }
        }
        positions = result
    }

    // MARK: Lists

    var upcomingBookings: [SlotBooking] {
        bookings.filter { $0.status == "confirmed" && $0.endDate > .now }.sorted { $0.startDate < $1.startDate }
    }

    var pastBookings: [SlotBooking] {
        bookings.filter { $0.isAttended || ($0.status == "confirmed" && $0.endDate <= .now) }
            .sorted { $0.startDate > $1.startDate }
    }

    var cancelledBookings: [SlotBooking] {
        bookings.filter { $0.status == "cancelled" }.sorted { $0.startDate > $1.startDate }
    }

    /// Waiting or holding an offer, offers first.
    var activeEntries: [WaitlistEntry] {
        entries.filter { $0.status.isActive && $0.startDate > .now }
            .sorted { ($0.hasLiveOffer ? 0 : 1, $0.startDate) < ($1.hasLiveOffer ? 0 : 1, $1.startDate) }
    }

    func booking(id: String) -> SlotBooking? { bookings.first { $0.id == id } }

    func entry(id: String) -> WaitlistEntry? { entries.first { $0.id == id } }

    func position(of entry: WaitlistEntry) -> Int? { entry.id.flatMap { positions[$0] } }

    /// The explorer's active entry for a slot, if they're already in line.
    func activeEntry(slotId: String) -> WaitlistEntry? {
        entries.first { $0.slotId == slotId && $0.status.isActive }
    }

    /// True if the booking was moved in the last day, to show the "Updated" tag.
    func wasRecentlyRescheduled(_ booking: SlotBooking) -> Bool {
        guard let date = booking.rescheduledAt else { return false }
        return Date.now.timeIntervalSince(date) < 24 * 3600
    }

    // MARK: Slots

    /// Upcoming sessions for an activity. Other explorers' sample sessions are hidden, and when
    /// the explorer's sample session starts at the same time as a catalog one, only theirs is kept.
    func slots(activityId: String) async throws -> [ListingSlot] {
        let uid = uid ?? ""
        let visible = try await service.fetchSlots(activityId: activityId)
            .filter { !WaitlistSampleData.isOtherUsersSlot($0.id, uid: uid) }
        let isOwnSample = { (slot: ListingSlot) in slot.id?.hasPrefix(WaitlistSampleData.slotPrefix) == true }
        var seen = Set<Date>()
        return (visible.filter(isOwnSample) + visible.filter { !isOwnSample($0) })
            .filter { seen.insert($0.startDate).inserted }
            .sorted { $0.startDate < $1.startDate }
    }

    /// Where the explorer would be in line if they joined now.
    func nextPosition(slotId: String) async -> Int {
        ((try? await service.fetchQueue(slotId: slotId))?.count ?? 0) + 1
    }

    // MARK: Waitlist actions

    /// Joins the waitlist for a full slot and returns the place in line.
    func join(slot: ListingSlot, listing: Listing, people: Int) async throws -> Int {
        guard let uid, let slotId = slot.id else { return 0 }
        let entry = WaitlistEntry(
            activityId: listing.id ?? slot.activityId, activityTitle: listing.title,
            activityCategory: listing.category, providerName: listing.providerName,
            location: listing.locationName, slotId: slotId, userId: uid, userName: userName,
            startDate: slot.startDate, endDate: slot.endDate, people: people,
            pricePerPerson: listing.pricePerPerson, status: .waiting, offerExpiresAt: nil, createdAt: .now
        )
        let saved = try await service.join(entry)
        entries.append(saved)
        await refreshPositions()
        return position(of: saved) ?? 1
    }

    func leave(_ entry: WaitlistEntry) async throws {
        try await service.close(entry, as: .left)
        notifier.clear(entry)
        replace(entry, status: .left)
        toast = "You left the waitlist for \(entry.activityTitle)."
        await refreshPositions()
    }

    /// Books the offered spot. Returns the new booking.
    func accept(_ entry: WaitlistEntry) async throws -> SlotBooking {
        guard let uid else { throw WaitlistService.WaitlistError.offerExpired }
        let booking = SlotBooking(
            reference: "PH-\(Int.random(in: 10_000...99_999))", activityId: entry.activityId,
            activityTitle: entry.activityTitle, activityCategory: entry.activityCategory,
            providerName: entry.providerName, location: entry.location, userId: uid, userName: userName,
            slotId: entry.slotId, startDate: entry.startDate, endDate: entry.endDate, people: entry.people,
            totalPrice: entry.totalPrice, status: "confirmed", paymentMethod: "payAtVenue",
            waitlistPosition: nil, createdAt: .now, moveResponse: nil
        )
        do {
            let saved = try await service.accept(entry, booking: booking)
            bookings.append(saved)
            replace(entry, status: .accepted)
            notifier.clear(entry)
            toast = "You're booked! \(saved.reference) is in your upcoming bookings."
            return saved
        } catch WaitlistService.WaitlistError.offerExpired {
            await expire(entry)
            throw WaitlistService.WaitlistError.offerExpired
        }
    }

    /// No thanks: gives the spot to the next person.
    func decline(_ entry: WaitlistEntry) async throws {
        try await service.close(entry, as: .declined)
        replace(entry, status: .declined)
        notifier.clear(entry)
        toast = "Spot released to the next person in line."
    }

    /// The 15 minutes ran out.
    func expire(_ entry: WaitlistEntry) async {
        guard self.entry(id: entry.id ?? "")?.status == .offered else { return }
        try? await service.close(entry, as: .expired)
        replace(entry, status: .expired)
        notifier.clear(entry)
    }

    /// Demo only: cancels another explorer's booking on the slot, as if they cancelled,
    /// so the waitlist offer and notification can be shown on one phone.
    func simulateCancellation(for entry: WaitlistEntry) async throws {
        guard let uid, let other = try await service.otherBooking(on: entry.slotId, excluding: uid) else {
            toast = "No other bookings left to cancel on this slot."
            return
        }
        try await service.cancel(other)
        toast = "\(other.displayName) cancelled. Spots were offered to the waitlist."
    }

    // MARK: Booking actions

    func cancel(_ booking: SlotBooking) async throws {
        try await service.cancel(booking)
        if let index = bookings.firstIndex(where: { $0.id == booking.id }) {
            bookings[index].status = "cancelled"
        }
        toast = "Booking cancelled. Your \(booking.people == 1 ? "spot was" : "spots were") offered to the waitlist."
    }

    func reschedule(_ booking: SlotBooking, to slot: ListingSlot) async throws {
        let moved = try await service.reschedule(booking, to: slot)
        if let index = bookings.firstIndex(where: { $0.id == booking.id }) {
            bookings[index] = moved
        }
        toast = "Booking moved to \(ProviderDateFormat.session(slot.startDate)). Your old slot was released for others."
    }

    private func replace(_ entry: WaitlistEntry, status: WaitlistStatus) {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries[index].status = status
    }
}
