import Foundation

/// The approved activities from the Figma (Pottery for Beginners, Sunset Kayak Tour, …),
/// published by sample providers. They're written to Firestore once so Explorers always
/// have something to discover, and used as an offline fallback.
enum ExplorerCatalog {
    static let idPrefix = "catalog_"

    struct Bundle {
        var listings: [Listing]
        var slots: [ListingSlot]
    }

    private struct Entry {
        let slug: String
        let title: String
        let category: ActivityCategory
        let provider: String
        let bio: String
        let location: String
        let latitude: Double
        let longitude: Double
        let price: Double
        let rating: Double
        let reviews: Int
        let bookings: Int
        let difficulty: DifficultyLevel
        let minutes: Int
        let groupSize: Int
        let setting: ActivitySetting
        let hour: Int
        let minute: Int
        let weekdays: Set<Int>           // 1 = Sunday … 7 = Saturday
        let description: String
    }

    private static let clayBio = "Family-run pottery studio in the heart of A'Ali, the village known for its kilns. Small groups and patient teachers."

    private static let entries: [Entry] = [
        Entry(slug: "pottery-for-beginners", title: "Pottery for Beginners", category: .pottery, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Clay Studio, A'Ali", latitude: 26.1546, longitude: 50.5266,
              price: 15, rating: 4.7, reviews: 32, bookings: 120, difficulty: .beginner, minutes: 120, groupSize: 8,
              setting: .indoor, hour: 13, minute: 30, weekdays: [7, 3],
              description: "Shape your first bowl on the wheel with a friendly local potter. All clay, tools and firing are included — just bring clothes you don't mind getting muddy."),
        Entry(slug: "wheel-throwing-class", title: "Wheel Throwing Class", category: .pottery, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Adliya, Manama", latitude: 26.2112, longitude: 50.5938,
              price: 18, rating: 4.5, reviews: 21, bookings: 64, difficulty: .intermediate, minutes: 150, groupSize: 6,
              setting: .indoor, hour: 18, minute: 0, weekdays: [2, 5],
              description: "Already made a bowl or two? Learn centring, pulling taller walls and trimming in a small hands-on class."),
        Entry(slug: "glaze-paint-night", title: "Glaze & Paint Night", category: .painting, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Clay Studio, Seef", latitude: 26.2347, longitude: 50.5402,
              price: 12, rating: 4.6, reviews: 18, bookings: 75, difficulty: .beginner, minutes: 120, groupSize: 10,
              setting: .familyFriendly, hour: 16, minute: 0, weekdays: [6, 1],
              description: "Paint and glaze your own mug with guidance from our ceramic artists. Snacks, aprons and all materials included."),
        Entry(slug: "arabic-calligraphy-basics", title: "Arabic Calligraphy Basics", category: .calligraphy, provider: "Al Riwaq Studio",
              bio: "A small art space in Adliya running workshops with Bahraini artists every week.",
              location: "Al Riwaq Gallery, Adliya", latitude: 26.2128, longitude: 50.5905,
              price: 12, rating: 4.6, reviews: 27, bookings: 88, difficulty: .beginner, minutes: 90, groupSize: 10,
              setting: .indoor, hour: 10, minute: 0, weekdays: [7, 4],
              description: "Learn to hold the qalam, mix ink and write your name in Naskh script with a master calligrapher."),
        Entry(slug: "palm-weaving-workshop", title: "Palm Weaving Workshop", category: .artsAndCrafts, provider: "Sa'af Weavers",
              bio: "Keeping Bahrain's palm-frond weaving alive with hands-on village workshops.",
              location: "Karbabad", latitude: 26.2310, longitude: 50.5240,
              price: 8, rating: 4.8, reviews: 15, bookings: 40, difficulty: .beginner, minutes: 120, groupSize: 12,
              setting: .familyFriendly, hour: 9, minute: 30, weekdays: [6],
              description: "Weave a small basket from dried palm fronds with craftswomen from Karbabad, one of the last weaving villages."),
        Entry(slug: "bahraini-cooking-class", title: "Bahraini Cooking Class", category: .cooking, provider: "Saffron Kitchen",
              bio: "A home-style kitchen in Adliya cooking the dishes Bahraini grandmothers make.",
              location: "Saffron Kitchen, Adliya", latitude: 26.2095, longitude: 50.5955,
              price: 18, rating: 4.9, reviews: 44, bookings: 150, difficulty: .beginner, minutes: 180, groupSize: 10,
              setting: .indoor, hour: 18, minute: 0, weekdays: [5, 7],
              description: "Cook machboos, balaleet and a pot of cardamom tea, then sit down and eat everything you made."),
        Entry(slug: "spice-souq-food-walk", title: "Spice Souq Food Walk", category: .cooking, provider: "Saffron Kitchen",
              bio: "A home-style kitchen in Adliya cooking the dishes Bahraini grandmothers make.",
              location: "Manama Souq", latitude: 26.2350, longitude: 50.5755,
              price: 10, rating: 4.7, reviews: 30, bookings: 96, difficulty: .beginner, minutes: 120, groupSize: 12,
              setting: .outdoor, hour: 17, minute: 0, weekdays: [6, 3],
              description: "Taste halwa, fresh khubz and spices through the lanes of Manama Souq with a local food guide."),
        Entry(slug: "sunset-kayak-tour", title: "Sunset Kayak Tour", category: .kayaking, provider: "Gulf Paddle Co.",
              bio: "Small-group paddling tours around Bahrain's bays and mangroves.",
              location: "Tubli Bay Marina, Tubli Bay", latitude: 26.1990, longitude: 50.5640,
              price: 20, rating: 4.8, reviews: 39, bookings: 132, difficulty: .beginner, minutes: 150, groupSize: 8,
              setting: .outdoor, hour: 17, minute: 0, weekdays: [7, 5],
              description: "Paddle across Tubli Bay as the sun goes down. Kayaks, life jackets and a short safety briefing included."),
        Entry(slug: "intro-to-pearl-diving", title: "Intro to Pearl Diving", category: .waterSports, provider: "Blue Reef Divers",
              bio: "Certified dive instructors sharing Bahrain's pearling heritage.",
              location: "Muharraq Pearling Path, Muharraq", latitude: 26.2560, longitude: 50.6130,
              price: 35, rating: 4.9, reviews: 22, bookings: 58, difficulty: .advanced, minutes: 240, groupSize: 6,
              setting: .outdoor, hour: 8, minute: 0, weekdays: [6],
              description: "Learn the history of the pearling path, then snorkel the oyster beds with a certified instructor."),
        Entry(slug: "mangrove-paddle", title: "Mangrove Paddle", category: .kayaking, provider: "Gulf Paddle Co.",
              bio: "Small-group paddling tours around Bahrain's bays and mangroves.",
              location: "Ras Sanad", latitude: 26.1810, longitude: 50.5800,
              price: 14, rating: 4.5, reviews: 12, bookings: 35, difficulty: .intermediate, minutes: 120, groupSize: 8,
              setting: .outdoor, hour: 7, minute: 30, weekdays: [7],
              description: "A calm morning paddle through the Ras Sanad mangrove reserve, spotting herons and crabs.")
    ]

    static func make() -> Bundle {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        var listings: [Listing] = []
        var slots: [ListingSlot] = []

        for (index, entry) in entries.enumerated() {
            let id = idPrefix + entry.slug
            let providerId = idPrefix + entry.provider.lowercased().filter { $0.isLetter }
            listings.append(Listing(
                id: id, providerId: providerId, providerName: entry.provider,
                title: entry.title, category: entry.category.rawValue, description: entry.description,
                pricePerPerson: entry.price, maxGroupSize: entry.groupSize,
                locationName: entry.location, latitude: entry.latitude, longitude: entry.longitude,
                photoURLs: [], status: .approved, adminNote: nil, fixItems: nil,
                reviewedAt: calendar.date(byAdding: .day, value: -60, to: today),
                bookingCount: entry.bookings, rating: entry.rating, reviewCount: entry.reviews,
                createdAt: calendar.date(byAdding: .year, value: -1, to: today) ?? today,
                submittedAt: calendar.date(byAdding: .day, value: -61, to: today) ?? today,
                difficulty: entry.difficulty.rawValue, durationMinutes: entry.minutes,
                setting: entry.setting.rawValue, providerBio: entry.bio
            ))

            // Sessions on the entry's weekdays for the next three weeks.
            for offset in 0..<21 {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                      entry.weekdays.contains(calendar.component(.weekday, from: day)),
                      let start = calendar.date(bySettingHour: entry.hour, minute: entry.minute, second: 0, of: day)
                else { continue }
                let booked = (index * 3 + offset) % (entry.groupSize + 1)
                slots.append(ListingSlot(
                    id: "\(id)_\(offset)", activityId: id, activityTitle: entry.title, providerId: providerId,
                    startDate: start, endDate: start.addingTimeInterval(Double(entry.minutes) * 60),
                    capacity: entry.groupSize, bookedCount: booked, waitlistCount: 0
                ))
            }
        }
        return Bundle(listings: listings, slots: slots)
    }
}
