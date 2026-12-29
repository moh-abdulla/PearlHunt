import Foundation
import FirebaseFirestore
import Observation

/// The signed-in user's blocked people, kept live.
/// Stored on the user's profile: `users/{uid}.blockedUserIds` (an array of uids).
/// Used by Messaging (F6) and by "Blocked Users" in Profile Settings (F5).
///
/// Start it once a user is signed in: `BlockList.shared.start(uid:)` (safe to call many times).
@MainActor
@Observable
final class BlockList {
    static let shared = BlockList()

    private(set) var blockedIds: Set<String> = []

    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var uid: String?
    private let service = BlockService()

    private init() {}

    func isBlocked(_ userId: String) -> Bool { blockedIds.contains(userId) }

    func start(uid: String) {
        guard self.uid != uid else { return }
        listener?.remove()
        self.uid = uid
        blockedIds = []
        listener = service.listenToBlockedIds(of: uid) { [weak self] ids in
            guard let self else { return }
            Task { @MainActor in self.blockedIds = ids }
        }
    }

    func block(_ userId: String) async throws {
        guard let uid else { return }
        blockedIds.insert(userId)          // update the screen straight away
        try await service.setBlocked(true, target: userId, by: uid)
    }

    func unblock(_ userId: String) async throws {
        guard let uid else { return }
        blockedIds.remove(userId)
        try await service.setBlocked(false, target: userId, by: uid)
    }
}

nonisolated struct BlockService {
    private var users: CollectionReference {
        Firestore.firestore().collection(ChatCollections.users)
    }

    func listenToBlockedIds(
        of uid: String,
        onChange: @escaping @Sendable (Set<String>) -> Void
    ) -> ListenerRegistration {
        users.document(uid).addSnapshotListener { snapshot, error in
            if let error {
                print("[Block] listener error:", error.localizedDescription)
                return
            }
            let ids = snapshot?.data()?["blockedUserIds"] as? [String] ?? []
            onChange(Set(ids))
        }
    }

    func setBlocked(_ blocked: Bool, target: String, by uid: String) async throws {
        let change = blocked ? FieldValue.arrayUnion([target]) : FieldValue.arrayRemove([target])
        // merge: true so it also works if the field doesn't exist yet.
        try await users.document(uid).setData(["blockedUserIds": change], merge: true)
    }

    /// Has `userId` blocked `target`? (Used so a blocked person can't keep messaging you.)
    func hasBlocked(userId: String, target: String) async -> Bool {
        guard let data = try? await users.document(userId).getDocument().data() else { return false }
        let ids = data["blockedUserIds"] as? [String] ?? []
        return ids.contains(target)
    }

    /// Names and photos for a list of uids (for the Blocked Users screen).
    func contacts(for ids: [String]) async -> [ChatContact] {
        var result: [ChatContact] = []
        for id in ids {
            let data = try? await users.document(id).getDocument().data()
            let name = (data?["fullName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "PearlHunt user"
            result.append(ChatContact(id: id, name: name, photoURL: data?["photoURL"] as? String))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }
}
