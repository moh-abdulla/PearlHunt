import Foundation
import FirebaseFirestore
import Observation

/// The signed-in user's blocked people, kept live.
/// Combines profile block IDs and friendship blocks for Messaging, Friends and Comments.
///
/// Start it once a user is signed in: `BlockList.shared.start(uid:)` (safe to call many times).
@MainActor
@Observable
final class BlockList {
    static let shared = BlockList()

    private var profileIds: Set<String> = []
    private var relationshipIds: Set<String> = []
    var blockedIds: Set<String> { profileIds.union(relationshipIds) }

    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var friendshipListener: ListenerRegistration?
    @ObservationIgnored private var uid: String?
    private let service = BlockService()

    private init() {}

    func isBlocked(_ userId: String) -> Bool {
        blockedIds.contains(userId)
    }

    func stop() {
        listener?.remove()
        friendshipListener?.remove()
        listener = nil
        friendshipListener = nil
        uid = nil
        profileIds = []
        relationshipIds = []
    }

    func start(uid: String) {
        guard self.uid != uid else { return }
        stop()
        self.uid = uid

        listener = service.listenToBlockedIds(of: uid) { [weak self] ids in
            Task { @MainActor [weak self] in
                guard let self, self.uid == uid else { return }
                self.profileIds = ids
            }
        }

        friendshipListener = service.listenToFriendshipBlocks(of: uid) { [weak self] ids in
            Task { @MainActor [weak self] in
                guard let self, self.uid == uid else { return }
                self.relationshipIds = ids
            }
        }
    }

    func block(_ userId: String) async throws {
        guard let uid, uid != userId else {
            throw BlockService.invalidBlock
        }
        try await service.setBlocked(true, target: userId, by: uid)
        guard self.uid == uid else { return }
        profileIds.insert(userId)
    }

    func unblock(_ userId: String) async throws {
        guard let uid, uid != userId else {
            throw BlockService.invalidBlock
        }
        try await service.setBlocked(false, target: userId, by: uid)
        guard self.uid == uid else { return }
        profileIds.remove(userId)
        relationshipIds.remove(userId)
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

    static var invalidBlock: NSError {
        NSError(domain: "PearlHunt.Block", code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Invalid blocking operation."])
    }

    private func pair(_ uid: String, _ target: String) -> DocumentReference {
        let id = [uid, target].sorted().map {
            Data($0.utf8).base64EncodedString()
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "+", with: "-")
        }.joined(separator: ".")
        return Firestore.firestore().collection("friendships").document(id)
    }

    func listenToFriendshipBlocks(
        of uid: String,
        onChange: @escaping @Sendable (Set<String>) -> Void
    ) -> ListenerRegistration {
        Firestore.firestore().collection("friendships")
            .whereField("memberIDs", arrayContains: uid)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("[Block] friendship listener:", error.localizedDescription)
                    return
                }

                let ids = (snapshot?.documents ?? []).compactMap { doc -> String? in
                    let data = doc.data()
                    guard data["status"] as? String == "blocked",
                          data["blockedBy"] as? String == uid else {
                        return nil
                    }
                    return (data["memberIDs"] as? [String])?.first { $0 != uid }
                }

                onChange(Set(ids))
            }
    }

    func setBlocked(_ blocked: Bool, target: String, by uid: String) async throws {
        guard uid != target else { throw Self.invalidBlock }

        let db = Firestore.firestore()
        let mine = users.document(uid)
        let other = users.document(target)
        let relationship = pair(uid, target)

        _ = try await db.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snapshot = try transaction.getDocument(relationship)
                let data = snapshot.data() ?? [:]

                if snapshot.exists {
                    let members = data["memberIDs"] as? [String] ?? []
                    guard Set(members) == Set([uid, target]) else {
                        throw Self.invalidBlock
                    }
                }

                let status = data["status"] as? String ?? "none"
                let owner = data["blockedBy"] as? String
                let previous = data["statusBeforeBlock"] as? String ?? "accepted"

                var myName = "PearlHunt user"
                var theirName = "PearlHunt user"
                var otherStillBlocks = false

                if blocked && !snapshot.exists {
                    myName = try transaction.getDocument(mine).data()?["fullName"] as? String ?? myName
                    theirName = try transaction.getDocument(other).data()?["fullName"] as? String ?? theirName
                } else if !blocked && status == "blocked" && owner == uid {
                    let otherData = try transaction.getDocument(other).data()
                    otherStillBlocks = (otherData?["blockedUserIds"] as? [String] ?? []).contains(uid)
                }

                let change = blocked
                    ? FieldValue.arrayUnion([target])
                    : FieldValue.arrayRemove([target])

                transaction.setData(
                    ["blockedUserIds": change],
                    forDocument: mine,
                    merge: true
                )

                if blocked {
                    if !snapshot.exists {
                        transaction.setData([
                            "id": relationship.documentID,
                            "memberIDs": [uid, target],
                            "senderID": uid,
                            "receiverID": target,
                            "senderName": myName,
                            "receiverName": theirName,
                            "status": "blocked",
                            "createdAt": Timestamp(date: Date()),
                            "blockedBy": uid,
                            "statusBeforeBlock": "none"
                        ], forDocument: relationship)
                    } else if status != "blocked" {
                        transaction.updateData([
                            "status": "blocked",
                            "blockedBy": uid,
                            "statusBeforeBlock": status
                        ], forDocument: relationship)
                    }
                } else if status == "blocked" && owner == uid {
                    if otherStillBlocks {
                        transaction.updateData([
                            "blockedBy": target
                        ], forDocument: relationship)
                    } else if previous == "accepted" || previous == "pending" {
                        transaction.updateData([
                            "status": previous,
                            "blockedBy": FieldValue.delete(),
                            "statusBeforeBlock": FieldValue.delete()
                        ], forDocument: relationship)
                    } else {
                        transaction.deleteDocument(relationship)
                    }
                }

                return nil
            } catch {
                errorPointer?.pointee = error as NSError
                return nil
            }
        }
    }

    func hasBlocked(userId: String, target: String) async -> Bool {
        if let data = try? await users.document(userId).getDocument().data(),
           (data["blockedUserIds"] as? [String] ?? []).contains(target) {
            return true
        }

        let data = try? await pair(userId, target).getDocument().data()

        return data?["status"] as? String == "blocked"
            && data?["blockedBy"] as? String == userId
    }

    /// Names and photos for a list of uids (for the Blocked Users screen).
    /// Uses their profile first. If it can't be read, uses the name saved in a chat you had with them,
    /// so the list shows real names instead of "PearlHunt user".
    func contacts(for ids: [String], me: String? = nil) async -> [ChatContact] {
        var namesFromChats: [String: String] = [:]
        if let me {
            namesFromChats = await chatNames(of: me)
        }
        var result: [ChatContact] = []
        for id in ids {
            let data = try? await users.document(id).getDocument().data()
            let profileName = (data?["fullName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            let username = (data?["username"] as? String).flatMap { $0.isEmpty ? nil : "@\($0)" }
            let name = profileName ?? namesFromChats[id] ?? username ?? "PearlHunt user"
            result.append(ChatContact(id: id, name: name, photoURL: data?["photoURL"] as? String))
        }
        return result.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Every name saved in the user's chats: [uid: name].
    private func chatNames(of uid: String) async -> [String: String] {
        let snapshot = try? await Firestore.firestore().collection(ChatCollections.conversations)
            .whereField("memberIds", arrayContains: uid)
            .getDocuments()
        var names: [String: String] = [:]
        for document in snapshot?.documents ?? [] {
            let memberNames = document.data()["memberNames"] as? [String: String] ?? [:]
            for (id, name) in memberNames where !name.isEmpty {
                names[id] = name
            }
        }
        return names
    }
}
