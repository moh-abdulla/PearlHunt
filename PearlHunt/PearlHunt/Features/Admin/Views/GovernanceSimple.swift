import Foundation
import UIKit
import FirebaseFirestore

struct SimpleEvent: Identifiable {
    var id: String
    var title: String
    var organizerId: String
    var verificationStatus: String
    var proofImageURL: String
}

struct SimpleBadge: Identifiable {
    var id: String
    var name: String
    var description: String
    var iconURL: String
}

struct SimpleUserBadge: Identifiable {
    var id: String
    var userId: String
    var badgeId: String
    var isActive: Bool
}

struct SimpleAuditLog: Identifiable {
    var id: String
    var actorId: String
    var action: String
    var targetId: String
    var notes: String
}

func uploadEventProof(image: UIImage) async throws -> String {
    guard let data = image.jpegData(compressionQuality: 0.7) else {
        throw NSError(domain: "GovernanceSimple", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode image as JPEG"])
    }
    let url = try await CloudinaryService.shared.uploadImage(data, folder: "events")
    return url.absoluteString
}

func writeSimpleAuditLog(adminId: String, action: String, targetId: String, notes: String) async throws {
    let db = Firestore.firestore()
    try await db.collection(FirestoreCollections.auditLogs).addDocument(data: [
        "actorId": adminId,
        "action": action,
        "targetId": targetId,
        "notes": notes,
        "createdAt": FieldValue.serverTimestamp()
    ])
}

func loadPendingEventsFromFirestore() async throws -> [SimpleEvent] {
    let db = Firestore.firestore()
    let snapshot = try await db.collection(FirestoreCollections.events)
        .whereField("verificationStatus", isEqualTo: "pending")
        .getDocuments()

    var list: [SimpleEvent] = []
    for doc in snapshot.documents {
        let d = doc.data()
        list.append(SimpleEvent(
            id: d["id"] as? String ?? doc.documentID,
            title: d["title"] as? String ?? "",
            organizerId: d["organizerId"] as? String ?? "",
            verificationStatus: d["verificationStatus"] as? String ?? "pending",
            proofImageURL: d["proofImageURL"] as? String ?? ""
        ))
    }
    return list
}

func loadSimpleAuditLogs() async throws -> [SimpleAuditLog] {
    let db = Firestore.firestore()
    let snapshot = try await db.collection(FirestoreCollections.auditLogs).getDocuments()

    var list: [SimpleAuditLog] = []
    for doc in snapshot.documents {
        let d = doc.data()
        list.append(SimpleAuditLog(
            id: d["id"] as? String ?? doc.documentID,
            actorId: d["actorId"] as? String ?? "",
            action: d["action"] as? String ?? "",
            targetId: d["targetId"] as? String ?? "",
            notes: d["notes"] as? String ?? ""
        ))
    }
    return list
}
