import Foundation
import FirebaseFirestore

/// Firestore reads and writes for F15 · Activity Waitlist & Rescheduling:
/// the explorer's bookings (`bookings`), waitlist entries (`waitlist`) and the slot
/// counters (`timeSlots.bookedCount` / `waitlistCount`) that change with them.
struct WaitlistService {
    enum WaitlistError: LocalizedError {
        case slotFull
        case offerExpired

        var errorDescription: String? {
            switch self {
            case .slotFull: "That slot no longer has enough spots. Pick another time."
            case .offerExpired: "This offer has ended and the spot went to the next person."
            }
        }
    }

    private var db: Firestore { Firestore.firestore() }
    private var slots: CollectionReference { db.collection(FirestoreCollections.timeSlots) }
    private var bookings: CollectionReference { db.collection(FirestoreCollections.bookings) }
    private var waitlist: CollectionReference { db.collection(FirestoreCollections.waitlist) }

    // MARK: Reads

    func fetchBookings(userId: String) async throws -> [SlotBooking] {
        let snapshot = try await bookings.whereField("userId", isEqualTo: userId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: SlotBooking.self) }
            .sorted { $0.startDate < $1.startDate }
    }

    func fetchEntries(userId: String) async throws -> [WaitlistEntry] {
        let snapshot = try await waitlist.whereField("userId", isEqualTo: userId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: WaitlistEntry.self) }
            .sorted { $0.startDate < $1.startDate }
    }

    /// Upcoming sessions for one activity, sorted by start time.
    func fetchSlots(activityId: String) async throws -> [ListingSlot] {
        let snapshot = try await slots.whereField("activityId", isEqualTo: activityId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: ListingSlot.self) }
            .filter { $0.startDate > .now }
            .sorted { $0.startDate < $1.startDate }
    }

    func fetchSlot(id: String) async throws -> ListingSlot? {
        try? await slots.document(id).getDocument().data(as: ListingSlot.self)
    }

    /// Everyone still in line (waiting or holding an offer) for a slot, first come first served.
    func fetchQueue(slotId: String) async throws -> [WaitlistEntry] {
        let snapshot = try await waitlist.whereField("slotId", isEqualTo: slotId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: WaitlistEntry.self) }
            .filter { $0.status.isActive }
            .sorted { $0.createdAt < $1.createdAt }
    }

    // MARK: Waitlist

    /// Adds the explorer to the end of the queue and counts them on the slot.
    func join(_ entry: WaitlistEntry) async throws -> WaitlistEntry {
        let batch = db.batch()
        let ref = waitlist.document()
        batch.setData(try Firestore.Encoder().encode(entry), forDocument: ref)
        batch.updateData(["waitlistCount": FieldValue.increment(Int64(1))], forDocument: slots.document(entry.slotId))
        try await batch.commit()
        var saved = entry
        saved.id = ref.documentID
        return saved
    }

    /// Takes the entry out of the queue (left, declined or expired). If it was holding an offer,
    /// the free spot is offered to the next person in line.
    @discardableResult
    func close(_ entry: WaitlistEntry, as status: WaitlistStatus) async throws -> WaitlistEntry? {
        guard let id = entry.id else { return nil }
        let batch = db.batch()
        batch.updateData(["status": status.rawValue], forDocument: waitlist.document(id))
        batch.updateData(["waitlistCount": FieldValue.increment(Int64(-1))], forDocument: slots.document(entry.slotId))
        try await batch.commit()
        guard entry.status == .offered else { return nil }
        return try await offerNextSpot(slotId: entry.slotId)
    }

    /// Offers the free spots on a slot to the first person in line whose group fits.
    /// Nothing happens if someone is already holding an offer, or the slot is still full.
    /// Returns the entry that was offered the spot.
    @discardableResult
    func offerNextSpot(slotId: String) async throws -> WaitlistEntry? {
        guard let slot = try await fetchSlot(id: slotId), slot.startDate > .now else { return nil }
        let queue = try await fetchQueue(slotId: slotId)
        guard !queue.contains(where: \.hasLiveOffer),
              var next = queue.first(where: { $0.status == .waiting && $0.people <= slot.spotsLeft }),
              let id = next.id
        else { return nil }

        let expires = Date.now.addingTimeInterval(WaitlistEntry.offerWindow)
        try await waitlist.document(id).updateData([
            "status": WaitlistStatus.offered.rawValue,
            "offerExpiresAt": Timestamp(date: expires)
        ])
        next.status = .offered
        next.offerExpiresAt = expires
        return next
    }

    /// Confirms an offered spot: creates the booking, takes the spots and closes the entry in one batch.
    func accept(_ entry: WaitlistEntry, booking: SlotBooking) async throws -> SlotBooking {
        guard let entryId = entry.id else { return booking }
        guard entry.hasLiveOffer else { throw WaitlistError.offerExpired }
        guard let slot = try await fetchSlot(id: entry.slotId), slot.spotsLeft >= entry.people else {
            throw WaitlistError.slotFull
        }
        let batch = db.batch()
        let bookingRef = bookings.document()
        batch.setData(try Firestore.Encoder().encode(booking), forDocument: bookingRef)
        batch.updateData(["status": WaitlistStatus.accepted.rawValue], forDocument: waitlist.document(entryId))
        batch.updateData(["bookedCount": FieldValue.increment(Int64(entry.people)),
                          "waitlistCount": FieldValue.increment(Int64(-1))],
                         forDocument: slots.document(entry.slotId))
        try await batch.commit()
        var saved = booking
        saved.id = bookingRef.documentID
        return saved
    }

    // MARK: Bookings

    /// Cancels a booking, frees its spots and offers them to the waitlist.
    func cancel(_ booking: SlotBooking) async throws {
        guard let id = booking.id else { return }
        let batch = db.batch()
        batch.updateData(["status": "cancelled"], forDocument: bookings.document(id))
        batch.updateData(["bookedCount": FieldValue.increment(Int64(-booking.people))],
                         forDocument: slots.document(booking.slotId))
        try await batch.commit()
        try await offerNextSpot(slotId: booking.slotId)
    }

    /// Moves a booking to another slot of the same activity: the new slot takes the spots,
    /// the old slot gets them back and they're offered to its waitlist.
    func reschedule(_ booking: SlotBooking, to slot: ListingSlot) async throws -> SlotBooking {
        guard let id = booking.id, let newSlotId = slot.id else { return booking }
        guard let fresh = try await fetchSlot(id: newSlotId), fresh.spotsLeft >= booking.people else {
            throw WaitlistError.slotFull
        }
        let now = Date.now
        let batch = db.batch()
        batch.updateData(["slotId": newSlotId,
                          "startDate": Timestamp(date: slot.startDate),
                          "endDate": Timestamp(date: slot.endDate),
                          "rescheduledAt": Timestamp(date: now)],
                         forDocument: bookings.document(id))
        batch.updateData(["bookedCount": FieldValue.increment(Int64(-booking.people))],
                         forDocument: slots.document(booking.slotId))
        batch.updateData(["bookedCount": FieldValue.increment(Int64(booking.people))],
                         forDocument: slots.document(newSlotId))
        try await batch.commit()
        try await offerNextSpot(slotId: booking.slotId)

        var moved = booking
        moved.slotId = newSlotId
        moved.startDate = slot.startDate
        moved.endDate = slot.endDate
        moved.rescheduledAt = now
        return moved
    }

    /// Someone else's confirmed booking on the slot, used by the demo "Simulate a cancellation".
    func otherBooking(on slotId: String, excluding userId: String) async throws -> SlotBooking? {
        let snapshot = try await bookings.whereField("slotId", isEqualTo: slotId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: SlotBooking.self) }
            .first { $0.userId != userId && $0.status == "confirmed" }
    }

    // MARK: Live updates

    /// Calls `onChange` whenever one of the explorer's waitlist entries changes,
    /// so an offer shows up (and notifies) as soon as someone else cancels.
    func listenToEntries(userId: String, onChange: @escaping ([WaitlistEntry]) -> Void) -> ListenerRegistration {
        waitlist.whereField("userId", isEqualTo: userId).addSnapshotListener { snapshot, _ in
            guard let snapshot else { return }
            onChange(snapshot.documents.compactMap { try? $0.data(as: WaitlistEntry.self) })
        }
    }

    // MARK: Sample data

    /// Writes the explorer's sample bookings, full slots and waitlist in one batch.
    func seed(_ sample: WaitlistSampleData.Bundle) async throws {
        let batch = db.batch()
        let encoder = Firestore.Encoder()
        for slot in sample.newSlots {
            guard let id = slot.id else { continue }
            batch.setData(try encoder.encode(slot), forDocument: slots.document(id))
        }
        for booking in sample.bookings {
            guard let id = booking.id else { continue }
            batch.setData(try encoder.encode(booking), forDocument: bookings.document(id))
        }
        for entry in sample.entries {
            guard let id = entry.id else { continue }
            batch.setData(try encoder.encode(entry), forDocument: waitlist.document(id))
        }
        try await batch.commit()
    }
}
