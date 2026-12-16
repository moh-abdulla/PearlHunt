import Foundation
import FirebaseFirestore

struct BookingService {
    private var db: Firestore { Firestore.firestore() }
    private var bookings: CollectionReference { db.collection(FirestoreCollections.bookings) }
    private var slots: CollectionReference { db.collection(FirestoreCollections.timeSlots) }
    private var listings: CollectionReference { db.collection(FirestoreCollections.listings) }

    func fetchActivity(id: String) async throws -> BookableActivity? {
        let snapshot = try await listings.document(id).getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: BookableActivity.self)
    }

    // shows the upcoming slots for one activity, the soonest first
    func fetchUpcomingSlots(activityId: String) async throws -> [TimeSlot] {
        let snapshot = try await slots.whereField("activityId", isEqualTo: activityId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: TimeSlot.self) }
            .filter { $0.startDate > .now }
            .sorted { $0.startDate < $1.startDate }
    }

    func fetchBookings(userId: String) async throws -> [Booking] {
        let snapshot = try await bookings.whereField("userId", isEqualTo: userId).getDocuments()
        return snapshot.documents.compactMap { try? $0.data(as: Booking.self) }
    }

    // saves the booking and takes the spots from the slot in one transaction,
    // two people can't both get the last spot this way
    func createBooking(_ booking: Booking) async throws -> Booking {
        let slotRef = slots.document(booking.slotId)
        let bookingRef = bookings.document()
        let data = try Firestore.Encoder().encode(booking)
        let people = booking.people

        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            let snapshot: DocumentSnapshot
            do {
                snapshot = try transaction.getDocument(slotRef)
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }

            let capacity = snapshot.data()?["capacity"] as? Int ?? 0
            let booked = snapshot.data()?["bookedCount"] as? Int ?? 0
            guard booked + people <= capacity else {
                errorPointer?.pointee = BookingError.notEnoughSpots(left: max(0, capacity - booked)).nsError
                return nil
            }

            transaction.updateData(["bookedCount": booked + people], forDocument: slotRef)
            transaction.setData(data, forDocument: bookingRef)
            return nil
        }

        var saved = booking
        saved.id = bookingRef.documentID
        return saved
    }

    // This marks the booking cancelled, saves the refund, and gives the spots back to the slot
    func cancelBooking(_ booking: Booking, refund: Double, paymentStatus: PaymentStatus) async throws {
        guard let id = booking.id else { return }
        let batch = db.batch()
        batch.updateData([
            "status": BookingStatus.cancelled.rawValue,
            "paymentStatus": paymentStatus.rawValue,
            "refundAmount": refund,
            "cancelledAt": Timestamp(date: .now)
        ], forDocument: bookings.document(id))
        batch.updateData(["bookedCount": FieldValue.increment(Int64(-booking.people))],
                         forDocument: slots.document(booking.slotId))
        try await batch.commit()
    }
}

enum BookingError: LocalizedError {
    case notEnoughSpots(left: Int)
    case notSignedIn

    var errorDescription: String? {
        switch self {
        case .notEnoughSpots(let left):
            left == 0 ? "Sorry, this time just filled up. Please pick another time."
                      : "Only \(left) \(left == 1 ? "spot is" : "spots are") left in this time. Choose fewer people."
        case .notSignedIn:
            "You need to be signed in to book."
        }
    }

    var nsError: NSError {
        NSError(domain: "PearlHunt.Booking", code: 1,
                userInfo: [NSLocalizedDescriptionKey: errorDescription ?? "Booking failed."])
    }
}
