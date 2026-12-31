import Foundation
import FirebaseFirestore

struct BookingService {
    private var db: Firestore { Firestore.firestore() }
    private var bookings: CollectionReference { db.collection(FirestoreCollections.bookings) }
    private var slots: CollectionReference { db.collection(FirestoreCollections.timeSlots) }
    private var listings: CollectionReference { db.collection(FirestoreCollections.listings) }

    //reading

    func fetchActivity(id: String) async throws -> BookableActivity? {
        let snapshot = try await listings.document(id).getDocument()
        guard snapshot.exists else { return nil }
        return try snapshot.data(as: BookableActivity.self)
    }

    // shows the upcoming slots for one activity, the soonest first
    // only sessions that haven't started yet are read, so old sessions don't cost reads.
    // this query needs the timeSlots index (activityId + startDate) in Firestore
    func fetchUpcomingSlots(activityId: String) async throws -> [TimeSlot] {
        let snapshot = try await slots
            .whereField("activityId", isEqualTo: activityId)
            .whereField("startDate", isGreaterThan: Timestamp(date: .now))
            .order(by: "startDate")
            .getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: TimeSlot.self) }
            .filter { $0.startDate > .now }
            .sorted { $0.startDate < $1.startDate }
    }

    func fetchBookings(userId: String) async throws -> [Booking] {
        let snapshot = try await bookings.whereField("userId", isEqualTo: userId).getDocuments()
        return snapshot.documents.compactMap { try? $0.data(as: Booking.self) }
    }

    // this is your place in line: 1 + everyone who joined the same time's waitlist before you
    func waitlistPosition(of booking: Booking) async throws -> Int {
        let snapshot = try await bookings
            .whereField("slotId", isEqualTo: booking.slotId)
            .whereField("status", isEqualTo: BookingStatus.waitlisted.rawValue)
            .getDocuments()
        let ahead = snapshot.documents
            .compactMap { try? $0.data(as: Booking.self) }
            .filter { $0.createdAt < booking.createdAt }
            .count
        return ahead + 1
    }

    // reviews (F7) only let people who attended write a review
    func hasAttended(userId: String, activityId: String) async -> Bool {
        guard let mine = try? await fetchBookings(userId: userId) else { return false }
        return mine.contains { $0.activityId == activityId && $0.status == .attended }
    }

    //booking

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

    // marks the booking cancelled, saves the refund, gives the spots back,
    // then offers them to the waitlist. it checks the booking is still confirmed first,
    // so tapping twice or cancelling on two phones can't give the spots back twice
    func cancelBooking(_ booking: Booking, refund: Double, paymentStatus: PaymentStatus) async throws {
        guard let id = booking.id else { return }
        let bookingRef = bookings.document(id)
        let slotRef = slots.document(booking.slotId)
        let people = booking.people
        let confirmed = BookingStatus.confirmed.rawValue
        let cancelled = BookingStatus.cancelled.rawValue
        let newPaymentStatus = paymentStatus.rawValue
        let changed = BookingError.bookingChanged.nsError

        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let current = try transaction.getDocument(bookingRef)
                let slot = try transaction.getDocument(slotRef)
                guard current.data()?["status"] as? String == confirmed else {
                    errorPointer?.pointee = changed
                    return nil
                }

                transaction.updateData([
                    "status": cancelled,
                    "paymentStatus": newPaymentStatus,
                    "refundAmount": refund,
                    "cancelledAt": Timestamp(date: .now)
                ], forDocument: bookingRef)
                if slot.exists {
                    let booked = slot.data()?["bookedCount"] as? Int ?? 0
                    transaction.updateData(["bookedCount": max(0, booked - people)], forDocument: slotRef)
                }
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        _ = try? await promoteWaitlist(slotId: booking.slotId)
    }

    //waitlist
    // adds a waitlisted booking. nothing is charged now; the card is saved (last 4 digits only), and if a spot
    // opens the booking is confirmed as pay at venue and the 50% deposit is charged to that card
    func joinWaitlist(_ booking: Booking) async throws -> Booking {
        let slotRef = slots.document(booking.slotId)
        let bookingRef = bookings.document()
        let data = try Firestore.Encoder().encode(booking)
        let people = booking.people
        let spotsAvailable = BookingError.spotsAvailable.nsError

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
            let waiting = snapshot.data()?["waitlistCount"] as? Int ?? 0

            // if there's room now, they should just book it instead
            guard booked + people > capacity else {
                errorPointer?.pointee = spotsAvailable
                return nil
            }

            transaction.setData(data, forDocument: bookingRef)
            transaction.updateData(["waitlistCount": waiting + 1], forDocument: slotRef)
            return nil
        }

        var saved = booking
        saved.id = bookingRef.documentID
        return saved
    }

    // only while they're still waiting. if they got the spot a moment ago it's a real booking now,
    // so it has to be cancelled instead
    func leaveWaitlist(_ booking: Booking) async throws {
        guard let id = booking.id else { return }
        let bookingRef = bookings.document(id)
        let slotRef = slots.document(booking.slotId)
        let waitlisted = BookingStatus.waitlisted.rawValue
        let gotSpot = BookingError.gotSpotAlready.nsError

        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let current = try transaction.getDocument(bookingRef)
                let slot = try transaction.getDocument(slotRef)
                guard current.data()?["status"] as? String == waitlisted else {
                    errorPointer?.pointee = gotSpot
                    return nil
                }

                transaction.deleteDocument(bookingRef)
                if slot.exists {
                    let waiting = slot.data()?["waitlistCount"] as? Int ?? 0
                    transaction.updateData(["waitlistCount": max(0, waiting - 1)], forDocument: slotRef)
                }
                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }

    // when spots free up, the people waiting get them in the order they joined.
    // anyone whose group doesn't fit keeps their place and the next person is checked.
    // returns how many bookings were confirmed
    @discardableResult
    func promoteWaitlist(slotId: String) async throws -> Int {
        let waitlisted = BookingStatus.waitlisted.rawValue
        let snapshot = try await bookings
            .whereField("slotId", isEqualTo: slotId)
            .whereField("status", isEqualTo: waitlisted)
            .getDocuments()

        let line: [(ref: DocumentReference, people: Int, hasDeposit: Bool)] = snapshot.documents
            .compactMap { try? $0.data(as: Booking.self) }
            .sorted { $0.createdAt < $1.createdAt }
            .compactMap { booking in
                guard let id = booking.id else { return nil }
                // waitlist places from before the deposit was added have no saved card, so they pay it all at the venue
                let hasDeposit = booking.cardLast4 != nil && (booking.depositAmount ?? 0) > 0
                return (bookings.document(id), booking.people, hasDeposit)
            }
        guard !line.isEmpty else { return 0 }

        let slotRef = slots.document(slotId)
        let confirmed = BookingStatus.confirmed.rawValue
        let payAtVenue = PaymentMethod.payAtVenue.rawValue
        let dueAtVenue = PaymentStatus.dueAtVenue.rawValue
        let depositPaid = PaymentStatus.depositPaid.rawValue
        let now = Timestamp(date: .now)

        let result = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let slot = try transaction.getDocument(slotRef)
                let capacity = slot.data()?["capacity"] as? Int ?? 0
                var booked = slot.data()?["bookedCount"] as? Int ?? 0
                let waiting = slot.data()?["waitlistCount"] as? Int ?? 0

                // a transaction has to do every read before any write,
                // so check who is still waiting first
                var stillWaiting: [(ref: DocumentReference, people: Int, hasDeposit: Bool)] = []
                for person in line {
                    let doc = try transaction.getDocument(person.ref)
                    if doc.data()?["status"] as? String == waitlisted {
                        stillWaiting.append(person)
                    }
                }

                var promoted = 0
                for person in stillWaiting where booked + person.people <= capacity {
                    var changes: [String: Any] = [
                        "status": confirmed,
                        "confirmedAt": now,
                        "promotedFromWaitlist": true,
                        "waitlistPosition": FieldValue.delete(),
                        "paymentMethod": payAtVenue,
                        "paymentStatus": person.hasDeposit ? depositPaid : dueAtVenue
                    ]
                    // the deposit is charged to the card saved when they joined (demo, nothing real is charged)
                    if person.hasDeposit {
                        changes["paidAt"] = now
                    }
                    transaction.updateData(changes, forDocument: person.ref)
                    booked += person.people
                    promoted += 1
                }

                if promoted > 0 {
                    transaction.updateData(["bookedCount": booked,
                                            "waitlistCount": max(0, waiting - promoted)],
                                           forDocument: slotRef)
                }
                return promoted
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
        return result as? Int ?? 0
    }

    // the explorer is fine with the new time after the provider moved the session.
    // the provider sees the answer on the session's screen (F2)
    func acceptMovedTime(_ booking: Booking) async throws {
        guard let id = booking.id else { return }
        try await bookings.document(id).updateData(["moveResponse": MoveResponse.confirmed.rawValue])
    }

    //rescheduling
    // moves a booking to another time of the same activity in one transaction:
    // the new time takes the spots and the old time gets them back
    func reschedule(_ booking: Booking, to newSlot: TimeSlot) async throws -> Booking {
        guard let id = booking.id, let newSlotId = newSlot.id else { return booking }
        let bookingRef = bookings.document(id)
        let oldSlotRef = slots.document(booking.slotId)
        let newSlotRef = slots.document(newSlotId)
        let people = booking.people
        let newStart = newSlot.startDate
        let newEnd = newSlot.endDate
        let now = Date.now
        let confirmed = BookingStatus.confirmed.rawValue
        let changed = BookingError.bookingChanged.nsError

        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            let snapshot: DocumentSnapshot
            let current: DocumentSnapshot
            do {
                current = try transaction.getDocument(bookingRef)
                snapshot = try transaction.getDocument(newSlotRef)
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }

            // it might have been cancelled on another phone
            guard current.data()?["status"] as? String == confirmed else {
                errorPointer?.pointee = changed
                return nil
            }

            let capacity = snapshot.data()?["capacity"] as? Int ?? 0
            let booked = snapshot.data()?["bookedCount"] as? Int ?? 0
            guard booked + people <= capacity else {
                errorPointer?.pointee = BookingError.notEnoughSpots(left: max(0, capacity - booked)).nsError
                return nil
            }

            transaction.updateData(["bookedCount": booked + people], forDocument: newSlotRef)
            transaction.updateData(["bookedCount": FieldValue.increment(Int64(-people))], forDocument: oldSlotRef)
            transaction.updateData([
                "slotId": newSlotId,
                "startDate": Timestamp(date: newStart),
                "endDate": Timestamp(date: newEnd),
                "rescheduledAt": Timestamp(date: now),
                "moveResponse": FieldValue.delete()
            ], forDocument: bookingRef)
            return nil
        }

        // the old time has free spots now, so offer them to its waitlist
        _ = try? await promoteWaitlist(slotId: booking.slotId)

        var moved = booking
        moved.slotId = newSlotId
        moved.startDate = newStart
        moved.endDate = newEnd
        moved.rescheduledAt = now
        moved.moveResponse = nil
        return moved
    }
}

enum BookingError: LocalizedError {
    case notEnoughSpots(left: Int)
    case notSignedIn
    case spotsAvailable
    case alreadyOnThisTime
    case clash(String)
    case waitlistClash(String)
    case notAvailable
    case alreadyStarted
    case tooLateToMove
    case bookingChanged
    case gotSpotAlready

    var errorDescription: String? {
        switch self {
        case .notEnoughSpots(let left):
            left == 0 ? "Sorry, this time just filled up. Please pick another time."
                      : "Only \(left) \(left == 1 ? "spot is" : "spots are") left in this time. Choose fewer people."
        case .notSignedIn:
            "You need to be signed in to book."
        case .spotsAvailable:
            "Spots just opened up for this time, so you can book it now instead."
        case .alreadyOnThisTime:
            "You already have a booking or a waitlist place for this time."
        case .clash(let title):
            "This clashes with your booking for \(title) at the same time."
        case .waitlistClash(let title):
            "You're on the waitlist for \(title) at the same time. Leave that waitlist first."
        case .notAvailable:
            "This activity isn't available to book right now."
        case .alreadyStarted:
            "This time isn't available anymore. Please go back and pick another one."
        case .tooLateToMove:
            "This booking starts in less than 2 days, so it can't be rescheduled."
        case .bookingChanged:
            "This booking has changed since you opened it. Pull down to refresh."
        case .gotSpotAlready:
            "You just got a spot, so you're not on the waitlist anymore. Pull down to refresh."
        }
    }

    var nsError: NSError {
        NSError(domain: "PearlHunt.Booking", code: 1,
                userInfo: [NSLocalizedDescriptionKey: errorDescription ?? "Booking failed."])
    }
}
