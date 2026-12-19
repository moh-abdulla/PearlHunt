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

    // saves the changes to an entry that already exists
    func updateEntry(_ entry: HobbyEntry) async throws {
        guard let id = entry.id else { return }
        try await entries.document(id).setData(try Firestore.Encoder().encode(entry))
    }

    //removes the entry from firestore. the photo stays on cloudinary,
    // because the app only has an upload preset and can't delete there
    func deleteEntry(_ entry: HobbyEntry) async throws {
        guard let id = entry.id else { return }
        try await entries.document(id).delete()
    }

    // the bookings this user has already added to their hobby log
    func loggedBookingIds(userId: String) async throws -> Set<String> {
        let mine = try await fetchEntries(userId: userId)
        return Set(mine.compactMap(\.bookingId))
    }
}
