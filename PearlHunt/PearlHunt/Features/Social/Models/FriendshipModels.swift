import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

// MARK: - F8 Friendship Models and Service

struct F8Friendship: Identifiable, Codable {

    let id: String
    let memberIDs: [String]
    let senderID: String
    let receiverID: String
    let senderName: String
    let receiverName: String
    var status: String
    let createdAt: Date
    var blockedBy: String? = nil
    var statusBeforeBlock: String? = nil

    func otherID(for uid: String) -> String {
        senderID == uid ? receiverID : senderID
    }

    func otherName(for uid: String) -> String {
        senderID == uid ? receiverName : senderName
    }
}

struct F8FriendPerson: Identifiable {
    let id: String
    let name: String
}

enum F8FriendsPage: String, Identifiable {

    case find
    case requests
    case profile
    case blocked

    var id: String { rawValue }

    var title: String {
        switch self {
        case .find: return "Find friends"
        case .requests: return "Friend requests"
        case .profile: return "Friend profile"
        case .blocked: return "Blocked users"
        }
    }
}
