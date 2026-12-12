
import Foundation
import FirebaseFirestore

struct HobbyEntry: Identifiable, Codable, Hashable {
    @DocumentID var id: String?
    var userId: String
    var title: String
    var category: String
    var date: Date
    var notes: String
    var photoURL: String?
    var visibility: EntryVisibility
    var bookingId: String?
    var createdAt: Date

    var dateText: String {
        date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }
    
    static let categories = ["Pottery", "Painting", "Calligraphy", "Arts & crafts", "Cooking", "Water sports", "Kayaking", "Outdoors"]
    static let notesLimit = 280
}

enum EntryVisibility: String, Codable, CaseIterable {
    case everyone
    case friends
    case onlyMe

    var label: String {
        switch self {
        case .everyone: "Everyone"
        case .friends: "Friends only"
        case .onlyMe: "Only me"
        }
    }

    var systemImage: String {
        switch self {
        case .everyone: "globe"
        case .friends: "person.2"
        case .onlyMe: "lock"
        }
    }
}

// made some sample data until the entries come from firestore itself
extension HobbyEntry {
    static var samples: [HobbyEntry] {
        [
            sample(title: "Pottery for Beginners", category: "Pottery", days: -2,
                   notes: "Tried making a couple vases, one came out a bit crooked but I love it!!",
                   visibility: .friends),
            sample(title: "Arabic Calligraphy Basics", category: "Arts & crafts", days: -14,
                   notes: "Learned some basics. It's harder than it looks people!", visibility: .everyone),
            sample(title: "Sunset Kayak Tour", category: "Water sports", days: -21,
                   notes: "Saw some cool birds flying! Should bring water next time though.", visibility: .everyone),
            sample(title: "Bahraini Cooking Class", category: "Cooking", days: -30,
                   notes: "Made some machboos and grape leaves. I took the recipe cards home.", visibility: .onlyMe),
            sample(title: "Glaze & Paint Night", category: "Arts & crafts", days: -45,
                   notes: "Painted a mug for mom.", visibility: .friends)
        ]
    }

    private static func sample(title: String, category: String, days: Int,
                               notes: String, visibility: EntryVisibility) -> HobbyEntry {
        let date = Calendar.current.date(byAdding: .day, value: days, to: .now) ?? .now
        return HobbyEntry(
            id: UUID().uuidString,
            userId: "sample-user",
            title: title,
            category: category,
            date: date,
            notes: notes,
            photoURL: nil,
            visibility: visibility,
            bookingId: nil,
            createdAt: date
        )
    }
}
