import Foundation
import FirebaseFirestore

// this saves hobby log badges in the badges and userBadges collections that the admin badge tools Feature 10 use
struct BadgeService {
    private var db: Firestore { Firestore.firestore() }
    private var catalog: CollectionReference { db.collection(FirestoreCollections.badges) }
    private var userBadges: CollectionReference { db.collection(FirestoreCollections.userBadges) }

    // active means the badges the user has now.
    // and everGiven means every badge they've ever had, so one an admin took away isn't given back automatically.
    // byAdmin is the active badges an admin gave by hand, which don't depend on the hobby log
    func fetchAwards(userId: String) async throws -> (active: Set<String>, everGiven: Set<String>, byAdmin: Set<String>) {
        let snapshot = try await userBadges.whereField("userId", isEqualTo: userId).getDocuments()
        var active: Set<String> = []
        var everGiven: Set<String> = []
        var byAdmin: Set<String> = []
        for document in snapshot.documents {
            guard let badgeId = document.data()["badgeId"] as? String else { continue }
            everGiven.insert(badgeId)
            if document.data()["isActive"] as? Bool == true {
                active.insert(badgeId)
                if document.data()["awardedBy"] as? String != "hobbyLog" {
                    byAdmin.insert(badgeId)
                }
            }
        }
        return (active, everGiven, byAdmin)
    }

    func award(_ badges: [AchievementBadge], to userId: String) async throws {
        guard !badges.isEmpty else { return }
        let batch = db.batch()

        for badge in badges {
            // add the badge to the catalog the first time anyone earns it, so admins can see it.
            // if it's already there it's left alone, in case an admin renamed it
            let catalogRef = catalog.document(badge.id)
            let inCatalog = try await catalogRef.getDocument().exists
            if !inCatalog {
                batch.setData([
                    "id": badge.id,
                    "name": badge.name,
                    "description": badge.howToEarn,
                    "iconURL": "",
                    "source": "hobbyLog",
                    "createdAt": FieldValue.serverTimestamp()
                ], forDocument: catalogRef)
            }

            // same document id and fields as an award made by an admin
            let awardRef = userBadges.document("\(userId)_\(badge.id)")
            batch.setData([
                "id": awardRef.documentID,
                "userId": userId,
                "badgeId": badge.id,
                "isActive": true,
                "awardedBy": "hobbyLog",
                "awardedAt": FieldValue.serverTimestamp()
            ], forDocument: awardRef)
        }

        try await batch.commit()
    }
}
