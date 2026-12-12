import Foundation

/// Sample bookings and waitlists for a new explorer account, so every F15 screen has something
/// to show: two bookings that can be rescheduled, a full Glaze & Paint Night where the explorer is
/// first in line, and a full Calligraphy class with someone already waiting.
/// Slot ids start with `wl_{uid}_` so each explorer gets their own copy.
enum WaitlistSampleData {
    static let slotPrefix = "wl_"

    struct Bundle {
        var newSlots: [ListingSlot]
        var bookings: [SlotBooking]
        var entries: [WaitlistEntry]
    }

    /// True for sample slots that belong to another explorer, which should stay hidden.
    static func isOtherUsersSlot(_ slotId: String?, uid: String) -> Bool {
        guard let slotId, slotId.hasPrefix(slotPrefix) else { return false }
        return !slotId.hasPrefix("\(slotPrefix)\(uid)_")
    }

    static func make(uid: String, userName: String) -> Bundle {
        let listings = ExplorerCatalog.make().listings
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var slots: [ListingSlot] = []
        var bookings: [SlotBooking] = []
        var entries: [WaitlistEntry] = []

        func listing(_ slug: String) -> Listing? {
            listings.first { $0.id == ExplorerCatalog.idPrefix + slug }
        }

        func start(days: Int, hour: Int, minute: Int = 0) -> Date {
            let day = calendar.date(byAdding: .day, value: days, to: today) ?? today
            return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }

        @discardableResult
        func addSlot(_ listing: Listing, _ number: Int, days: Int, hour: Int, minute: Int = 0,
                     capacity: Int, booked: Int, waiting: Int = 0) -> ListingSlot {
            let begin = start(days: days, hour: hour, minute: minute)
            let slot = ListingSlot(
                id: "\(slotPrefix)\(uid)_\(listing.id ?? "")_\(number)",
                activityId: listing.id ?? "", activityTitle: listing.title, providerId: listing.providerId,
                startDate: begin, endDate: begin.addingTimeInterval(Double(listing.durationMinutes ?? 120) * 60),
                capacity: capacity, bookedCount: booked, waitlistCount: waiting
            )
            slots.append(slot)
            return slot
        }

        func addBooking(_ listing: Listing, slotId: String, start: Date, end: Date, people: Int,
                        status: String, reference: String, user: String = uid, name: String = userName) {
            bookings.append(SlotBooking(
                id: "\(slotPrefix)\(uid)_\(reference)", reference: reference,
                activityId: listing.id ?? "", activityTitle: listing.title, activityCategory: listing.category,
                providerName: listing.providerName, location: listing.locationName,
                userId: user, userName: name, slotId: slotId, startDate: start, endDate: end,
                people: people, totalPrice: listing.pricePerPerson * Double(people),
                status: status, paymentMethod: "payAtVenue", waitlistPosition: nil,
                createdAt: calendar.date(byAdding: .day, value: -3, to: .now) ?? .now, moveResponse: nil
            ))
        }

        func addEntry(_ listing: Listing, slot: ListingSlot, user: String, name: String, people: Int,
                      hoursAgo: Double, key: String) {
            entries.append(WaitlistEntry(
                id: "\(slotPrefix)\(uid)_\(key)", activityId: listing.id ?? "", activityTitle: listing.title,
                activityCategory: listing.category, providerName: listing.providerName,
                location: listing.locationName, slotId: slot.id ?? "", userId: user, userName: name,
                startDate: slot.startDate, endDate: slot.endDate, people: people,
                pricePerPerson: listing.pricePerPerson, status: .waiting, offerExpiresAt: nil,
                createdAt: Date.now.addingTimeInterval(-hoursAgo * 3600)
            ))
        }

        // Pottery for Beginners: booked for 2, with two other dates to move to.
        if let pottery = listing("pottery-for-beginners") {
            let booked = addSlot(pottery, 1, days: 2, hour: 13, minute: 30, capacity: 8, booked: 5)
            addSlot(pottery, 2, days: 5, hour: 13, minute: 30, capacity: 8, booked: 3)
            addSlot(pottery, 3, days: 9, hour: 13, minute: 30, capacity: 8, booked: 7)
            addBooking(pottery, slotId: booked.id ?? "", start: booked.startDate, end: booked.endDate,
                       people: 2, status: "confirmed", reference: "PH-48213")
        }

        // Sunset Kayak Tour: booked for 1.
        if let kayak = listing("sunset-kayak-tour") {
            let booked = addSlot(kayak, 1, days: 4, hour: 17, capacity: 8, booked: 4)
            addSlot(kayak, 2, days: 11, hour: 17, capacity: 8, booked: 2)
            addBooking(kayak, slotId: booked.id ?? "", start: booked.startDate, end: booked.endDate,
                       people: 1, status: "confirmed", reference: "PH-48377")
        }

        // Glaze & Paint Night: full, the explorer is first in line. Fatima's booking is the one
        // "Simulate a cancellation" cancels.
        if let glaze = listing("glaze-paint-night") {
            let full = addSlot(glaze, 1, days: 3, hour: 16, capacity: 10, booked: 10, waiting: 1)
            addSlot(glaze, 2, days: 10, hour: 16, capacity: 10, booked: 6)
            addBooking(glaze, slotId: full.id ?? "", start: full.startDate, end: full.endDate, people: 2,
                       status: "confirmed", reference: "PH-48390", user: "sample_fatima", name: "Fatima Ali")
            addEntry(glaze, slot: full, user: uid, name: userName, people: 2, hoursAgo: 5, key: "glaze_me")
        }

        // Arabic Calligraphy Basics: full with Ahmed already waiting, so joining puts the explorer 2nd.
        if let calligraphy = listing("arabic-calligraphy-basics") {
            let full = addSlot(calligraphy, 1, days: 6, hour: 10, capacity: 10, booked: 10, waiting: 1)
            addSlot(calligraphy, 2, days: 13, hour: 10, capacity: 10, booked: 4)
            addBooking(calligraphy, slotId: full.id ?? "", start: full.startDate, end: full.endDate, people: 1,
                       status: "confirmed", reference: "PH-48415", user: "sample_ahmed_b", name: "Maryam Jaffar")
            addEntry(calligraphy, slot: full, user: "sample_ahmed", name: "Ahmed Hasan", people: 1,
                     hoursAgo: 20, key: "calligraphy_ahmed")
        }

        // History for the Past and Cancelled tabs.
        if let cooking = listing("bahraini-cooking-class") {
            let begin = start(days: -14, hour: 18)
            addBooking(cooking, slotId: "\(slotPrefix)\(uid)_past", start: begin, end: begin.addingTimeInterval(3 * 3600),
                       people: 2, status: "attended", reference: "PH-47302")
        }
        if let diving = listing("intro-to-pearl-diving") {
            let begin = start(days: 8, hour: 8)
            addBooking(diving, slotId: "\(slotPrefix)\(uid)_cancelled", start: begin, end: begin.addingTimeInterval(4 * 3600),
                       people: 1, status: "cancelled", reference: "PH-47555")
        }

        return Bundle(newSlots: slots, bookings: bookings, entries: entries)
    }
}
