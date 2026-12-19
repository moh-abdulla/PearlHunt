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
 
