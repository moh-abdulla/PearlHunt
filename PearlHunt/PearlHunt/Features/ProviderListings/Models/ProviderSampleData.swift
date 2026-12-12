import Foundation

/// Sample listings, slots, bookings and requests for a provider account, matching the Figma screens.
/// Used to fill a brand-new provider account the first time, and as an offline fallback
/// when Firestore can't be reached. Dates are relative to today so the calendar always has events.
enum ProviderSampleData {
    struct Bundle {
        var listings: [Listing]
        var slots: [ListingSlot]
        var bookings: [SlotBooking]
        var requests: [SlotBookingRequest]
    }

    static func make(providerId: String, providerName: String) -> Bundle {
        let pottery = Listing(
            id: "\(providerId)_pottery-for-beginners",
            providerId: providerId, providerName: providerName,
            title: "Pottery for Beginners", category: ActivityCategory.pottery.rawValue,
            description: "Shape your first bowl on the wheel with a friendly local potter. All clay, tools and firing included.",
            pricePerPerson: 15, maxGroupSize: 8,
            locationName: "Clay Studio, A'Ali", latitude: 26.1546, longitude: 50.5266,
            photoURLs: [], status: .approved, adminNote: nil, fixItems: nil,
            reviewedAt: day(-40), bookingCount: 32, rating: 4.7, reviewCount: 32,
            createdAt: day(-45), submittedAt: day(-45)
        )
        let glaze = Listing(
            id: "\(providerId)_glaze-paint-night",
            providerId: providerId, providerName: providerName,
            title: "Glaze & Paint Night", category: ActivityCategory.painting.rawValue,
            description: "Paint and glaze your own mug with guidance from our ceramic artists. Snacks, aprons and all materials included.",
            pricePerPerson: 12, maxGroupSize: 10,
            locationName: "Seef, Manama", latitude: 26.2347, longitude: 50.5402,
            photoURLs: [], status: .pending, adminNote: nil, fixItems: nil,
            reviewedAt: nil, bookingCount: 0, rating: 0, reviewCount: 0,
            createdAt: day(-2), submittedAt: day(-2)
        )
        let kidsCamp = Listing(
            id: "\(providerId)_kids-clay-camp",
            providerId: providerId, providerName: providerName,
            title: "Kids Clay Camp", category: ActivityCategory.artsAndCrafts.rawValue,
            description: "A three-day clay camp for children aged 8–12. Hand-building, painting and a small exhibition on the last day.",
            pricePerPerson: 25, maxGroupSize: 12,
            locationName: "Clay Studio, A'Ali", latitude: 26.1546, longitude: 50.5266,
            photoURLs: [], status: .rejected,
            adminNote: "Please add safety information for children and the parent/guardian policy. The cover photo is too dark.",
            fixItems: [
                ListingFixItem(title: "Add safety briefing", detail: "Required for activities with under-12s", kind: .safety, isDone: false),
                ListingFixItem(title: "Replace cover photo", detail: "Min. 1200 × 800, well lit", kind: .photo, isDone: false),
                ListingFixItem(title: "Price and dates", detail: "No changes needed", kind: .details, isDone: true)
            ],
            reviewedAt: day(-1), bookingCount: 0, rating: 0, reviewCount: 0,
            createdAt: day(-5), submittedAt: day(-5)
        )

        // (listing, day offset, start hour, booked, waitlist)
        let plan: [(Listing, Int, Int, Int, Int)] = [
            (pottery, 0, 10, 6, 1),
            (pottery, 1, 10, 8, 0),
            (glaze, 1, 16, 2, 0),
            (pottery, 7, 10, 5, 0),
            (glaze, 8, 16, 0, 0),
            (pottery, 14, 10, 3, 0)
        ]

        var slots: [ListingSlot] = []
        var bookings: [SlotBooking] = []
        var nameIndex = 0
        var reference = 48_100

        for (index, item) in plan.enumerated() {
            let (listing, offset, hour, booked, waitlist) = item
            let start = time(day(offset), hour: hour)
            let slot = ListingSlot(
                id: "\(listing.id ?? "")_slot\(index)",
                activityId: listing.id ?? "", activityTitle: listing.title, providerId: providerId,
                startDate: start, endDate: start.addingTimeInterval(2 * 3600),
                capacity: listing.maxGroupSize, bookedCount: booked, waitlistCount: waitlist
            )
            slots.append(slot)

            // Today's session uses the exact attendees from the Figma screen.
            let people: [(String, Int, String, Bool)]
            if index == 0 {
                people = [("Sara Ali", 2, "PH-48213", true), ("Yousif Ahmed", 1, "PH-48190", true),
                          ("Maryam Isa", 1, "PH-48177", false), ("Hamad Jaber", 2, "PH-48160", false)]
            } else {
                var generated: [(String, Int, String, Bool)] = []
                var remaining = booked
                while remaining > 0 {
                    let size = min(remaining, nameIndex % 3 == 0 ? 2 : 1)
                    reference += 7
                    generated.append((names[nameIndex % names.count], size, "PH-\(reference)", false))
                    nameIndex += 1
                    remaining -= size
                }
                people = generated
            }

            for (number, person) in people.enumerated() {
                bookings.append(SlotBooking(
                    id: "\(slot.id ?? "")_b\(number)",
                    reference: person.2, activityId: listing.id ?? "", activityTitle: listing.title,
                    activityCategory: listing.category, providerName: providerName, location: listing.locationName,
                    userId: "sample-explorer-\(number)", userName: person.0, slotId: slot.id ?? "",
                    startDate: slot.startDate, endDate: slot.endDate, people: person.1,
                    totalPrice: listing.pricePerPerson * Double(person.1),
                    status: person.3 ? "attended" : "confirmed", paymentMethod: "payAtVenue",
                    waitlistPosition: nil, createdAt: day(-3), moveResponse: nil
                ))
            }
        }

        let requests = [
            SlotBookingRequest(id: "\(slots[0].id ?? "")_r0", activityId: pottery.id ?? "", slotId: slots[0].id ?? "",
                               userId: "sample-explorer-fh", userName: "Fatima Hasan", people: 1,
                               status: .pending, createdAt: day(-1))
        ]

        return Bundle(listings: [pottery, glaze, kidsCamp], slots: slots, bookings: bookings, requests: requests)
    }

    private static let names = [
        "Noor Khalid", "Ahmed Saleh", "Layla Hassan", "Ali Mansoor", "Zainab Ebrahim",
        "Hussain Abbas", "Reem Yusuf", "Mariam Jassim", "Omar Fakhro", "Huda Salman"
    ]

    private static func day(_ offset: Int) -> Date {
        let calendar = Calendar.current
        return calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: .now)) ?? .now
    }

    private static func time(_ day: Date, hour: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: day) ?? day
    }
}
