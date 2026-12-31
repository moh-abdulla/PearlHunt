import Foundation
import UIKit

/// The approved activities from the Figma (Pottery for Beginners, Sunset Kayak Tour, …),
/// published by sample providers. They're written to Firestore once so Explorers always
/// have something to discover, and used as an offline fallback.
enum ExplorerCatalog {
    static let idPrefix = "catalog_"

    /// The photo for an activity, shipped in the asset catalog as "activity-<slug>".
    /// Activities without a photo keep the category gradient.
    static func photoURLs(for slug: String) -> [String] {
        let name = "activity-\(slug)"
        return UIImage(named: name) == nil ? [] : ["asset:" + name]   // shown by ListingPhoto
    }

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
        let weekdays: Set<Int>           // 1 = Sunday … 7 = Saturday
        let times: [String]              // "18:00", Sunday to Thursday
        let weekendTimes: [String]       // Friday and Saturday
        let description: String
    }

    private static let clayBio = "Family-run pottery studio in the heart of A'Ali, the village known for its kilns. Small groups and patient teachers."

    private static let entries: [Entry] = [
        Entry(slug: "pottery-for-beginners", title: "Pottery for Beginners", category: .pottery, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Clay Studio, A'Ali", latitude: 26.1546, longitude: 50.5266,
              price: 15, rating: 4.7, reviews: 32, bookings: 120, difficulty: .beginner, minutes: 120, groupSize: 8,
              setting: .indoor, weekdays: [1, 3, 4, 6, 7],
              times: ["10:00", "18:00"], weekendTimes: ["10:00", "15:00", "18:00"],
              description: "Shape your first bowl on the wheel with a friendly local potter. All clay, tools and firing are included — just bring clothes you don't mind getting muddy."),
        Entry(slug: "wheel-throwing-class", title: "Wheel Throwing Class", category: .pottery, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Adliya, Manama", latitude: 26.2112, longitude: 50.5938,
              price: 18, rating: 4.5, reviews: 21, bookings: 64, difficulty: .intermediate, minutes: 150, groupSize: 6,
              setting: .indoor, weekdays: [2, 4, 7],
              times: ["10:30", "18:30"], weekendTimes: ["10:00", "16:00"],
              description: "Already made a bowl or two? Learn centring, pulling taller walls and trimming in a small hands-on class."),
        Entry(slug: "glaze-paint-night", title: "Glaze & Paint Night", category: .painting, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Clay Studio, Seef", latitude: 26.2347, longitude: 50.5402,
              price: 12, rating: 4.6, reviews: 18, bookings: 75, difficulty: .beginner, minutes: 120, groupSize: 10,
              setting: .familyFriendly, weekdays: [3, 5, 6, 7],
              times: ["16:30", "19:00"], weekendTimes: ["13:00", "16:30", "19:30"],
              description: "Paint and glaze your own mug with guidance from our ceramic artists. Snacks, aprons and all materials included."),
        Entry(slug: "arabic-calligraphy-basics", title: "Arabic Calligraphy Basics", category: .calligraphy, provider: "Al Riwaq Studio",
              bio: "A small art space in Adliya running workshops with Bahraini artists every week.",
              location: "Al Riwaq Gallery, Adliya", latitude: 26.2128, longitude: 50.5905,
              price: 12, rating: 4.6, reviews: 27, bookings: 88, difficulty: .beginner, minutes: 90, groupSize: 10,
              setting: .indoor, weekdays: [1, 4, 7],
              times: ["10:00", "17:30", "19:30"], weekendTimes: ["10:00", "12:00", "16:00"],
              description: "Learn to hold the qalam, mix ink and write your name in Naskh script with a master calligrapher."),
        Entry(slug: "palm-weaving-workshop", title: "Palm Weaving Workshop", category: .artsAndCrafts, provider: "Sa'af Weavers",
              bio: "Keeping Bahrain's palm-frond weaving alive with hands-on village workshops.",
              location: "Karbabad", latitude: 26.2310, longitude: 50.5240,
              price: 8, rating: 4.8, reviews: 15, bookings: 40, difficulty: .beginner, minutes: 120, groupSize: 12,
              setting: .familyFriendly, weekdays: [2, 6, 7],
              times: ["10:00", "17:00"], weekendTimes: ["09:30", "16:00"],
              description: "Weave a small basket from dried palm fronds with craftswomen from Karbabad, one of the last weaving villages."),
        Entry(slug: "bahraini-cooking-class", title: "Bahraini Cooking Class", category: .cooking, provider: "Saffron Kitchen",
              bio: "A home-style kitchen in Adliya cooking the dishes Bahraini grandmothers make.",
              location: "Saffron Kitchen, Adliya", latitude: 26.2095, longitude: 50.5955,
              price: 18, rating: 4.9, reviews: 44, bookings: 150, difficulty: .beginner, minutes: 180, groupSize: 10,
              setting: .indoor, weekdays: [1, 3, 5, 7],
              times: ["12:00", "18:30"], weekendTimes: ["11:00", "18:00"],
              description: "Cook machboos, balaleet and a pot of cardamom tea, then sit down and eat everything you made."),
        Entry(slug: "spice-souq-food-walk", title: "Spice Souq Food Walk", category: .cooking, provider: "Saffron Kitchen",
              bio: "A home-style kitchen in Adliya cooking the dishes Bahraini grandmothers make.",
              location: "Manama Souq", latitude: 26.2350, longitude: 50.5755,
              price: 10, rating: 4.7, reviews: 30, bookings: 96, difficulty: .beginner, minutes: 120, groupSize: 12,
              setting: .outdoor, weekdays: [3, 5, 6, 7],
              times: ["09:00", "16:30"], weekendTimes: ["09:00", "16:30", "19:00"],
              description: "Taste halwa, fresh khubz and spices through the lanes of Manama Souq with a local food guide."),
        Entry(slug: "sunset-kayak-tour", title: "Sunset Kayak Tour", category: .kayaking, provider: "Gulf Paddle Co.",
              bio: "Small-group paddling tours around Bahrain's bays and mangroves.",
              location: "Tubli Bay Marina, Tubli Bay", latitude: 26.1990, longitude: 50.5640,
              price: 20, rating: 4.8, reviews: 39, bookings: 132, difficulty: .beginner, minutes: 150, groupSize: 8,
              setting: .outdoor, weekdays: [2, 4, 5, 6, 7],
              times: ["15:30"], weekendTimes: ["15:00"],
              description: "Paddle across Tubli Bay as the sun goes down. Kayaks, life jackets and a short safety briefing included."),
        Entry(slug: "intro-to-pearl-diving", title: "Intro to Pearl Diving", category: .waterSports, provider: "Blue Reef Divers",
              bio: "Certified dive instructors sharing Bahrain's pearling heritage.",
              location: "Muharraq Pearling Path, Muharraq", latitude: 26.2560, longitude: 50.6130,
              price: 35, rating: 4.9, reviews: 22, bookings: 58, difficulty: .advanced, minutes: 240, groupSize: 6,
              setting: .outdoor, weekdays: [6, 7],
              times: [], weekendTimes: ["07:30", "12:30"],
              description: "Learn the history of the pearling path, then snorkel the oyster beds with a certified instructor."),
        Entry(slug: "mangrove-paddle", title: "Mangrove Paddle", category: .kayaking, provider: "Gulf Paddle Co.",
              bio: "Small-group paddling tours around Bahrain's bays and mangroves.",
              location: "Ras Sanad", latitude: 26.1810, longitude: 50.5800,
              price: 14, rating: 4.5, reviews: 12, bookings: 35, difficulty: .intermediate, minutes: 120, groupSize: 8,
              setting: .outdoor, weekdays: [1, 6, 7],
              times: ["07:00", "16:00"], weekendTimes: ["07:00", "10:00", "15:00"],
              description: "A calm morning paddle through the Ras Sanad mangrove reserve, spotting herons and crabs."),
        Entry(slug: "desert-stargazing-camp", title: "Desert Stargazing Camp", category: .outdoors, provider: "Desert Nights Bahrain",
              bio: "Evening camps in the Sakhir desert with telescopes, campfires and Bahraini hospitality.",
              location: "Sakhir Desert Camp, Sakhir", latitude: 26.0300, longitude: 50.5200,
              price: 25, rating: 4.8, reviews: 36, bookings: 110, difficulty: .beginner, minutes: 180, groupSize: 16,
              setting: .outdoor, weekdays: [5, 6, 7],
              times: ["19:00"], weekendTimes: ["19:00"],
              description: "Spot planets through a telescope, learn the stars Bahraini sailors used to navigate and share karak by the campfire."),
        Entry(slug: "tree-of-life-walk", title: "Tree of Life Sunrise Walk", category: .outdoors, provider: "Heritage Trails BH",
              bio: "Local guides telling the stories behind Bahrain's landmarks.",
              location: "Shajarat al-Hayat, Jebel Dukhan", latitude: 25.9940, longitude: 50.5833,
              price: 9, rating: 4.6, reviews: 24, bookings: 70, difficulty: .beginner, minutes: 90, groupSize: 14,
              setting: .outdoor, weekdays: [6, 7],
              times: [], weekendTimes: ["06:00", "16:30"],
              description: "Watch the sun rise over the desert at the 400-year-old Tree of Life and hear how it survives with no visible water source."),
        Entry(slug: "bahrain-fort-heritage-walk", title: "Bahrain Fort Heritage Walk", category: .outdoors, provider: "Heritage Trails BH",
              bio: "Local guides telling the stories behind Bahrain's landmarks.",
              location: "Qal'at al-Bahrain, Karbabad", latitude: 26.2330, longitude: 50.5200,
              price: 7, rating: 4.7, reviews: 41, bookings: 125, difficulty: .beginner, minutes: 120, groupSize: 15,
              setting: .familyFriendly, weekdays: [1, 3, 5, 6, 7],
              times: ["10:00", "16:00"], weekendTimes: ["09:00", "12:00", "15:30"],
              description: "Walk through 4,000 years of Dilmun history at the UNESCO World Heritage fort, ending at the sea wall for sunset."),
        Entry(slug: "amwaj-snorkel-trip", title: "Amwaj Snorkel & Reef Trip", category: .waterSports, provider: "Blue Reef Divers",
              bio: "Certified dive instructors sharing Bahrain's pearling heritage.",
              location: "Amwaj Marina, Amwaj Islands", latitude: 26.2930, longitude: 50.6600,
              price: 28, rating: 4.7, reviews: 19, bookings: 52, difficulty: .intermediate, minutes: 180, groupSize: 8,
              setting: .outdoor, weekdays: [5, 6, 7],
              times: ["08:30", "12:30"], weekendTimes: ["08:30", "13:00"],
              description: "A short boat ride to the reef off Amwaj, with masks, fins and a guide pointing out fish, rays and coral."),
        Entry(slug: "stand-up-paddleboarding", title: "Stand-Up Paddleboarding", category: .waterSports, provider: "Gulf Paddle Co.",
              bio: "Small-group paddling tours around Bahrain's bays and mangroves.",
              location: "Marassi Beach, Diyar Al Muharraq", latitude: 26.2700, longitude: 50.6450,
              price: 16, rating: 4.6, reviews: 17, bookings: 48, difficulty: .beginner, minutes: 90, groupSize: 10,
              setting: .outdoor, weekdays: [2, 4, 6, 7],
              times: ["07:00", "16:00"], weekendTimes: ["07:00", "09:00", "15:30"],
              description: "Find your balance on calm, shallow water with an instructor, then paddle along the beach."),
        Entry(slug: "jet-ski-coast-tour", title: "Jet Ski Coast Tour", category: .waterSports, provider: "Bander Watersports",
              bio: "Licensed jet ski and boat tours from the east coast.",
              location: "Al Bander, Sitra", latitude: 26.1550, longitude: 50.6370,
              price: 40, rating: 4.5, reviews: 26, bookings: 90, difficulty: .intermediate, minutes: 60, groupSize: 6,
              setting: .outdoor, weekdays: [1, 2, 3, 4, 5, 6, 7],
              times: ["15:00", "16:30"], weekendTimes: ["10:00", "11:30", "14:00", "15:30"],
              description: "Follow a guide along the coast to the Al Dar islands on a two-seater jet ski. Safety briefing and life jackets included."),
        Entry(slug: "dhow-sunset-cruise", title: "Traditional Dhow Sunset Cruise", category: .waterSports, provider: "Muharraq Makers",
              bio: "Muharraq craftspeople and captains sharing the island's sea-faring life.",
              location: "Muharraq Dhow Harbour, Muharraq", latitude: 26.2480, longitude: 50.6080,
              price: 15, rating: 4.9, reviews: 48, bookings: 160, difficulty: .beginner, minutes: 120, groupSize: 20,
              setting: .familyFriendly, weekdays: [4, 5, 6, 7],
              times: ["16:00", "18:30"], weekendTimes: ["16:00", "18:30"],
              description: "Sail a wooden dhow past the Manama skyline at sunset with Arabic coffee, dates and stories from a pearling family."),
        Entry(slug: "kitesurfing-for-beginners", title: "Kitesurfing for Beginners", category: .waterSports, provider: "Zallaq Kite School",
              bio: "IKO-certified instructors on Bahrain's windiest beach.",
              location: "Zallaq Beach, Zallaq", latitude: 26.0480, longitude: 50.4800,
              price: 45, rating: 4.7, reviews: 14, bookings: 33, difficulty: .beginner, minutes: 180, groupSize: 4,
              setting: .outdoor, weekdays: [3, 6, 7],
              times: ["09:00", "13:00"], weekendTimes: ["09:00", "13:30"],
              description: "Learn to fly a trainer kite on the sand, then get towed through the shallow lagoon in a harness."),
        Entry(slug: "watercolour-landscapes", title: "Watercolour Landscapes", category: .painting, provider: "Al Riwaq Studio",
              bio: "A small art space in Adliya running workshops with Bahraini artists every week.",
              location: "Saar Art Garden, Saar", latitude: 26.1880, longitude: 50.4880,
              price: 14, rating: 4.6, reviews: 20, bookings: 61, difficulty: .beginner, minutes: 120, groupSize: 10,
              setting: .outdoor, weekdays: [3, 7],
              times: ["09:00", "15:30"], weekendTimes: ["08:30", "15:30"],
              description: "Paint palm groves and old farmhouses in loose watercolour washes. Paper, paints and brushes provided."),
        Entry(slug: "kids-canvas-painting", title: "Kids' Canvas Painting", category: .painting, provider: "Little Artists Studio",
              bio: "Creative classes for children aged 5–12 in Riffa.",
              location: "Little Artists Studio, Riffa", latitude: 26.1290, longitude: 50.5550,
              price: 8, rating: 4.8, reviews: 33, bookings: 140, difficulty: .beginner, minutes: 75, groupSize: 12,
              setting: .familyFriendly, weekdays: [3, 6, 7],
              times: ["16:30"], weekendTimes: ["10:00", "12:00", "16:00"],
              description: "Children paint a colourful canvas to take home while parents relax in the café. Aprons included."),
        Entry(slug: "henna-art-workshop", title: "Henna Art Workshop", category: .artsAndCrafts, provider: "Muharraq Makers",
              bio: "Muharraq craftspeople and captains sharing the island's sea-faring life.",
              location: "Bin Matar House, Muharraq", latitude: 26.2540, longitude: 50.6110,
              price: 10, rating: 4.7, reviews: 22, bookings: 66, difficulty: .beginner, minutes: 90, groupSize: 10,
              setting: .indoor, weekdays: [2, 4, 7],
              times: ["16:00", "18:00"], weekendTimes: ["11:00", "17:00"],
              description: "Learn traditional Khaleeji henna patterns, mix your own paste and practise on paper before your hand."),
        Entry(slug: "scented-candle-making", title: "Scented Candle Making", category: .artsAndCrafts, provider: "Wick & Oud",
              bio: "A Juffair studio blending candles with oud, rose and jasmine.",
              location: "Wick & Oud Studio, Juffair", latitude: 26.2120, longitude: 50.6040,
              price: 13, rating: 4.5, reviews: 16, bookings: 44, difficulty: .beginner, minutes: 90, groupSize: 10,
              setting: .indoor, weekdays: [1, 3, 5, 6],
              times: ["17:00", "19:00"], weekendTimes: ["11:00", "16:00", "19:00"],
              description: "Blend your own scent with oud, rose and jasmine oils and pour two soy candles to take home."),
        Entry(slug: "arabic-coffee-dates", title: "Arabic Coffee & Dates Tasting", category: .cooking, provider: "Saffron Kitchen",
              bio: "A home-style kitchen in Adliya cooking the dishes Bahraini grandmothers make.",
              location: "Bin Matar House, Muharraq", latitude: 26.2545, longitude: 50.6105,
              price: 6, rating: 4.8, reviews: 29, bookings: 85, difficulty: .beginner, minutes: 60, groupSize: 14,
              setting: .familyFriendly, weekdays: [1, 3, 5, 6, 7],
              times: ["10:30", "17:00"], weekendTimes: ["10:30", "15:00", "17:00"],
              description: "Roast and brew gahwa with cardamom and saffron, pour from a dallah, and taste five kinds of Bahraini dates."),
        Entry(slug: "bahraini-bread-baking", title: "Bahraini Bread & Sweets Baking", category: .cooking, provider: "Muharraq Makers",
              bio: "Muharraq craftspeople and captains sharing the island's sea-faring life.",
              location: "Muharraq Souq, Muharraq", latitude: 26.2570, longitude: 50.6120,
              price: 11, rating: 4.7, reviews: 18, bookings: 50, difficulty: .beginner, minutes: 120, groupSize: 10,
              setting: .indoor, weekdays: [3, 6, 7],
              times: ["09:30", "16:00"], weekendTimes: ["08:00", "11:00"],
              description: "Slap khubz onto a hot tannour oven, fry luqaimat with date syrup and take a box of sweets home."),
        Entry(slug: "thuluth-calligraphy-studio", title: "Thuluth Calligraphy Studio", category: .calligraphy, provider: "Al Riwaq Studio",
              bio: "A small art space in Adliya running workshops with Bahraini artists every week.",
              location: "Al Riwaq Gallery, Adliya", latitude: 26.2130, longitude: 50.5910,
              price: 20, rating: 4.9, reviews: 11, bookings: 28, difficulty: .advanced, minutes: 150, groupSize: 6,
              setting: .indoor, weekdays: [2, 4],
              times: ["10:00", "18:30"], weekendTimes: [],
              description: "For students who know Naskh: master the flowing Thuluth script and compose a short phrase on handmade paper."),
        Entry(slug: "hand-built-ceramics", title: "Hand-Built Ceramics", category: .pottery, provider: "Clay Studio Bahrain",
              bio: clayBio, location: "Clay Studio, A'Ali", latitude: 26.1560, longitude: 50.5300,
              price: 13, rating: 4.6, reviews: 15, bookings: 42, difficulty: .beginner, minutes: 120, groupSize: 8,
              setting: .familyFriendly, weekdays: [4, 7],
              times: ["10:30", "17:00"], weekendTimes: ["10:30", "14:00", "17:00"],
              description: "No wheel needed: pinch, coil and slab-build a plate and a small vase, then choose a glaze colour."),
        Entry(slug: "coastal-cycling-tour", title: "Coastal Cycling Tour", category: .outdoors, provider: "Ride Bahrain",
              bio: "Guided bike tours around Manama's waterfront and islands.",
              location: "Bahrain Bay Promenade, Manama", latitude: 26.2420, longitude: 50.5860,
              price: 12, rating: 4.5, reviews: 21, bookings: 64, difficulty: .intermediate, minutes: 120, groupSize: 12,
              setting: .outdoor, weekdays: [6, 7],
              times: [], weekendTimes: ["06:30", "16:00"],
              description: "Ride from Bahrain Bay along the corniche to Muharraq on a city bike, with a breakfast stop by the water."),
        Entry(slug: "desert-horse-riding", title: "Desert Horse Riding", category: .outdoors, provider: "Desert Nights Bahrain",
              bio: "Evening camps in the Sakhir desert with telescopes, campfires and Bahraini hospitality.",
              location: "Sakhir Equestrian Stables, Sakhir", latitude: 26.0400, longitude: 50.5330,
              price: 30, rating: 4.8, reviews: 25, bookings: 72, difficulty: .intermediate, minutes: 90, groupSize: 6,
              setting: .outdoor, weekdays: [5, 6, 7],
              times: ["07:30", "15:30"], weekendTimes: ["07:30", "09:30", "15:30"],
              description: "Ride an Arabian horse across the Sakhir dunes with an experienced handler. Helmets provided.")
    ]

    /// Sessions are in Bahrain time on every phone, so each one gets the same id everywhere.
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Bahrain") ?? .current
        return calendar
    }()

    /// How far ahead sample sessions are published. Three weeks, the same window Discover reads:
    /// every session is a Firestore document, so more weeks only cost reads on the booking screen.
    static let sessionDays = 21

    /// "catalog_pottery-for-beginners_20270104_1800": the same session always gets the same id,
    /// so missing sessions can be topped up without touching ones that already have bookings.
    static func slotId(listingId: String, start: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: start)
        return String(format: "%@_%04d%02d%02d_%02d%02d", listingId,
                      c.year ?? 0, c.month ?? 0, c.day ?? 0, c.hour ?? 0, c.minute ?? 0)
    }

    /// Seats already taken in a sample session: sessions this week and at weekends fill up
    /// (some are full, so the waitlist shows); ones further away are mostly free.
    private static func sampleBooked(capacity: Int, seed: Int, weekend: Bool, daysAway: Int) -> Int {
        let roll = seed % 10
        if daysAway < 7 && weekend && roll < 4 { return capacity }                 // sold out
        let share: Double = daysAway < 7 ? 0.6 : daysAway < 21 ? 0.35 : 0.15
        let booked = Int((Double(capacity) * share).rounded()) + roll % 3 - (weekend ? 0 : 1)
        return min(capacity - 1, max(0, booked))
    }

    /// Puts the file's place and level back on a sample activity loaded from Firestore. The
    /// catalog is only written to Firestore once, so later corrections here (e.g. Kitesurfing
    /// for Beginners being Beginner, not Advanced) wouldn't reach existing copies otherwise.
    static func applyCurrentDetails(to listing: inout Listing) {
        guard let id = listing.id, id.hasPrefix(idPrefix),
              let entry = entries.first(where: { idPrefix + $0.slug == id }) else { return }
        listing.locationName = entry.location
        listing.latitude = entry.latitude
        listing.longitude = entry.longitude
        listing.difficulty = entry.difficulty.rawValue
    }

    static func make() -> Bundle {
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
                photoURLs: photoURLs(for: entry.slug), status: .approved, adminNote: nil, fixItems: nil,
                reviewedAt: calendar.date(byAdding: .day, value: -60, to: today),
                bookingCount: entry.bookings, rating: entry.rating, reviewCount: entry.reviews,
                createdAt: calendar.date(byAdding: .year, value: -1, to: today) ?? today,
                submittedAt: calendar.date(byAdding: .day, value: -61, to: today) ?? today,
                difficulty: entry.difficulty.rawValue, durationMinutes: entry.minutes,
                setting: entry.setting.rawValue, providerBio: entry.bio
            ))

            // Sessions on the entry's weekdays for the next six weeks, at its weekday or weekend times.
            for offset in 0..<sessionDays {
                guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { continue }
                let weekday = calendar.component(.weekday, from: day)
                guard entry.weekdays.contains(weekday) else { continue }
                for time in weekday >= 6 ? entry.weekendTimes : entry.times {
                    let parts = time.split(separator: ":").compactMap { Int($0) }
                    guard parts.count == 2,
                          let start = calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day),
                          start > .now
                    else { continue }
                    slots.append(ListingSlot(
                        id: slotId(listingId: id, start: start), activityId: id, activityTitle: entry.title,
                        providerId: providerId, startDate: start,
                        endDate: start.addingTimeInterval(Double(entry.minutes) * 60),
                        capacity: entry.groupSize,
                        bookedCount: sampleBooked(capacity: entry.groupSize, seed: index * 7 + offset * 3 + parts[0],
                                                  weekend: weekday >= 6, daysAway: offset),
                        waitlistCount: 0
                    ))
                }
            }
        }
        return Bundle(listings: listings, slots: slots)
    }
}
