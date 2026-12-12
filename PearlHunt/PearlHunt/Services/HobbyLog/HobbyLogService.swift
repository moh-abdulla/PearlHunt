import Foundation
import FirebaseFirestore

struct HobbyLogService {
    private var entries: CollectionReference {
        Firestore.firestore().collection(FirestoreCollections.hobbyEntries)
    }

    // these are the user's entries, newest will be first
    func fetchEntries(userId: String) async throws -> [HobbyEntry] {
        let snapshot = try await entries.whereField("userId", isEqualTo: userId).getDocuments()
        return snapshot.documents
            .compactMap { try? $0.data(as: HobbyEntry.self) }
            .sorted { $0.date > $1.date }
    }

    func addEntry(_ entry: HobbyEntry) async throws -> HobbyEntry {
        let ref = entries.document()
        try await ref.setData(try Firestore.Encoder().encode(entry))
        var saved = entry
        saved.id = ref.documentID
        return saved
    }
}
