import SwiftUI
import UIKit
import UniformTypeIdentifiers
import PhotosUI
import FirebaseFirestore

@MainActor
func f8ReadReports(
    _ collection: CollectionReference,
    uid: String
) async throws -> (Int, [String: F8ReportReason]) {

    let count = try await collection.count
        .getAggregation(source: .server)

    let own = try await collection.document(uid).getDocument()

    var reports: [String: F8ReportReason] = [:]

    if let raw = own.data()?["reason"] as? String,
       let reason = F8ReportReason(rawValue: raw) {
        reports[uid] = reason
    }

    return (count.count.intValue, reports)
}

@MainActor
func f8WriteReport(
    _ collection: CollectionReference,
    uid: String,
    reason: F8ReportReason?
) async throws {

    let document = collection.document(uid)

    if let reason {
        try await document.setData([
            "reporterID": uid,
            "reason": reason.rawValue,
            "createdAt": FieldValue.serverTimestamp()
        ])
    } else {
        try await document.delete()
    }
}
