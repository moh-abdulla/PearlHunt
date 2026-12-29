import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

// MARK: - Social Models

enum F8ReportReason: String, CaseIterable, Codable {
    case spam = "Spam or advertising"
    case offensive = "Offensive or abusive"
    case fake = "Fake or misleading"
    case other = "Other"
}

struct F8Comment: Identifiable, Codable {
    var id = UUID()
    var authorName: String
    var text: String
    var createdAt: Date = .now
    var authorID: String? = nil
    var edited = false
    var replyToName: String? = nil
    var replyToID: UUID? = nil
    var threadRootID: UUID? = nil
    var deleted: Bool? = nil
    var isDeleted: Bool { deleted == true }
    // Optional for compatibility with comments saved before this update.
    var likedBy: Set<String>? = nil
    var reports: [String: F8ReportReason] = [:]
    var remoteReportCount: Int? = nil

    var reportCount: Int {
        remoteReportCount ?? reports.count
    }

}

struct F8Post: Identifiable, Codable {
    var id = UUID()
    var initials: String
    var name: String
    var time: String
    var tag: String
    var caption: String
    var imageName: String
    var likes: Int
    var isHighlight: Bool
    var commentEntries: [F8Comment] = []
    var authorID: String? = nil
    var edited = false
    var likedBy: Set<String> = []
    var reports: [String: F8ReportReason] = [:]
    var remoteReportCount: Int? = nil

    var reportCount: Int {
        remoteReportCount ?? reports.count
    }

    var eventName: String? = nil
    var photos: [Data] = []
    var activityTitle: String? = nil
    var activityCategory: String? = nil
    var activityPhotoURL: String? = nil
    var createdAt: Date = .now
    var highlightPhotoURLs: [String]? = nil

}

let f8ReportLimit = 5
let f8TextLimit = 500
let f8CommentLimit = 200
let f8HighlightLimit = 500

enum F8HighlightPublishError: LocalizedError {

    case unavailable
    case invalid

    var errorDescription: String? {

        switch self {

        case .unavailable:
            return "Publishing is unavailable. Please try again."

        case .invalid:
            return "Enter an event name, caption and 1 to 3 photos."
        }
    }
}

