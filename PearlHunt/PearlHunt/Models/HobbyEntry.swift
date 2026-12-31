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
    static let titleLimit = 80
}
 
enum EntryVisibility: String, Codable, CaseIterable {
    case everyone
    case friends
    case onlyMe
 
    // the choice saved in Settings > Privacy & visibility (F5) as the default for new entries
    init?(privacySetting: String) {
        switch privacySetting {
        case "Public": self = .everyone
        case "Friends only": self = .friends
        case "Private": self = .onlyMe
        default: return nil
        }
    }
 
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
 
