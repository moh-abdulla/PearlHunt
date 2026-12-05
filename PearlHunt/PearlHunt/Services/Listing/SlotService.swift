import Foundation
import FirebaseFirestore

/// Reads and writes event time slots (`timeSlots`), the bookings made for them (`bookings`)
/// and booking requests that need the provider's approval (`bookingRequests`).
struct SlotService {
    private var db: Firestore { Firestore.firestore() }
    private var slots: CollectionReference { db.collection(FirestoreCollections.timeSlots) }
    private var bookings: CollectionReference { db.collection(FirestoreCollections.bookings) }
    private var requests: CollectionReference { db.collection(FirestoreCollections.bookingRequests) }

    // MARK: Slots

    /// Every slot for the provider's listings, sorted by start time.
    func fetchSlots(providerId: String) async throws -> [ListingSlot] {
        let snapshot = try await slots.whereField("providerId", isEqualTo: providerId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: ListingSlot.self) }
            .sorted { $0.startDate < $1.startDate }
    }

    /// Saves several new slots in one batch and returns them with their ids.
    func addSlots(_ newSlots: [ListingSlot]) async throws -> [ListingSlot] {
        let batch = db.batch()
        var saved: [ListingSlot] = []
        for slot in newSlots {
            let ref = slots.document()
            batch.setData(try Firestore.Encoder().encode(slot), forDocument: ref)
            var copy = slot
            copy.id = ref.documentID
            saved.append(copy)
        }
        try await batch.commit()
        return saved
    }

    /// Keeps the title stored on each slot in sync after a listing is renamed.
    func renameSlots(activityId: String, to title: String) async throws {
        let snapshot = try await slots.whereField("activityId", isEqualTo: activityId).getDocuments()
        guard !snapshot.documents.isEmpty else { return }
        let batch = db.batch()
        for document in snapshot.documents {
            batch.updateData(["activityTitle": title], forDocument: document.reference)
        }
        try await batch.commit()
    }

    func deleteSlot(id: String) async throws {
        try await slots.document(id).delete()
    }

    /// Moves a slot to a new time. Every active booking is marked as waiting for the explorer's reply.
    func moveSlot(_ slot: ListingSlot, to start: Date, end: Date, bookingIds: [String]) async throws {
        guard let id = slot.id else { return }
        let batch = db.batch()
        batch.updateData(["startDate": Timestamp(date: start), "endDate": Timestamp(date: end)],
                         forDocument: slots.document(id))
        for bookingId in bookingIds {
            batch.updateData(["startDate": Timestamp(date: start),
                              "endDate": Timestamp(date: end),
                              "moveResponse": MoveResponse.waiting.rawValue],
                             forDocument: bookings.document(bookingId))
        }
        try await batch.commit()
    }

    // MARK: Bookings

    func fetchBookings(slotId: String) async throws -> [SlotBooking] {
        let snapshot = try await bookings.whereField("slotId", isEqualTo: slotId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: SlotBooking.self) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    /// Marks a booking as attended (checked in) or back to confirmed.
    func setAttended(bookingId: String, _ attended: Bool) async throws {
        try await bookings.document(bookingId).updateData(["status": attended ? "attended" : "confirmed"])
    }

    // MARK: Requests

    func fetchPendingRequests(slotId: String) async throws -> [SlotBookingRequest] {
        let snapshot = try await requests.whereField("slotId", isEqualTo: slotId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: SlotBookingRequest.self) }
            .filter { $0.status == .pending }
    }

    /// Accepts a request: creates the confirmed booking and adds the spots to the slot, in one batch.
    func acceptRequest(_ request: SlotBookingRequest, booking: SlotBooking) async throws -> SlotBooking {
        guard let requestId = request.id else { return booking }
        let batch = db.batch()
        let bookingRef = bookings.document()
        batch.setData(try Firestore.Encoder().encode(booking), forDocument: bookingRef)
        batch.updateData(["status": SlotBookingRequest.Status.accepted.rawValue], forDocument: requests.document(requestId))
        batch.updateData(["bookedCount": FieldValue.increment(Int64(booking.people))], forDocument: slots.document(booking.slotId))
        try await batch.commit()
        var saved = booking
        saved.id = bookingRef.documentID
        return saved
    }

    func declineRequest(_ request: SlotBookingRequest) async throws {
        guard let id = request.id else { return }
        try await requests.document(id).updateData(["status": SlotBookingRequest.Status.declined.rawValue])
    }

    // MARK: Sample data

    /// Writes a full set of sample data in one batch, so a new provider account has something to show.
    func seed(listings: [Listing], slots newSlots: [ListingSlot], bookings newBookings: [SlotBooking],
              requests newRequests: [SlotBookingRequest]) async throws {
        let batch = db.batch()
        let encoder = Firestore.Encoder()
        for listing in listings {
            guard let id = listing.id else { continue }
            batch.setData(try encoder.encode(listing), forDocument: db.collection(FirestoreCollections.listings).document(id))
        }
        for slot in newSlots {
            guard let id = slot.id else { continue }
            batch.setData(try encoder.encode(slot), forDocument: slots.document(id))
        }
        for booking in newBookings {
            guard let id = booking.id else { continue }
            batch.setData(try encoder.encode(booking), forDocument: bookings.document(id))
        }
        for request in newRequests {
            guard let id = request.id else { continue }
            batch.setData(try encoder.encode(request), forDocument: requests.document(id))
        }
        try await batch.commit()
    }
}
