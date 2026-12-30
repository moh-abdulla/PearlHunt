import Foundation
import Observation
import FirebaseFirestore

@MainActor
@Observable
final class F8FriendsViewModel {
    private let session: SessionStore

    init(session: SessionStore) {
        self.session = session
    }

    var relationships: [F8Friendship] = []
    var blockedContacts: [ChatContact] = []
    var results: [F8FriendPerson] = []
    var searchText = ""
    var page: F8FriendsPage?
    var requestTab = 0
    var selectedFriend: F8Friendship?
    var personToBlock: F8FriendPerson?
    var showBlockConfirmation = false
    var showOptions = false
    var busy = false
    var searched = false
    var message: String?
    var messageID = UUID()
    var error: String?

    var uid: String {
        session.currentUser?.id ?? ""
    }

    var friends: [F8Friendship] {
        relationships.filter { $0.status == "accepted" && !BlockList.shared.isBlocked($0.otherID(for: uid)) }
    }

    var received: [F8Friendship] {
        relationships.filter {
            $0.status == "pending" && $0.receiverID == uid && !BlockList.shared.isBlocked($0.otherID(for: uid))
        }
    }

    var sent: [F8Friendship] {
        relationships.filter {
            $0.status == "pending" && $0.senderID == uid && !BlockList.shared.isBlocked($0.otherID(for: uid))
        }
    }

    var blocked: [F8FriendPerson] {
        let legacy = relationships.filter {
            $0.status == "blocked" && $0.blockedBy == uid
        }

        let ids = BlockList.shared.blockedIds

        return ids.map { id in
            let name = blockedContacts.first {
                $0.id == id && $0.name != "PearlHunt user"
            }?.name
                ?? legacy.first { $0.otherID(for: uid) == id }?.otherName(for: uid)
                ?? "PearlHunt user"

            return F8FriendPerson(id: id, name: name)
        }.sorted {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    func loadBlockedContacts() async {
        let currentID = uid
        guard !currentID.isEmpty else { return }
        let ids = blocked.map { $0.id }
        let people = await BlockService().contacts(for: ids, me: currentID)
        guard uid == currentID, !Task.isCancelled else { return }
        blockedContacts = people
    }

    func clearStatus() {
        messageID = UUID()
        message = nil
        error = nil
    }

    private func showMessage(_ text: String) {
        let id = UUID()
        messageID = id
        message = text.isEmpty ? nil : text

        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))

            if messageID == id {
                message = nil
            }
        }
    }

    // MARK: - Firebase

    @MainActor
    func loadFriends() async {

        guard !uid.isEmpty else { return }

        let currentID = uid
        BlockList.shared.start(uid: currentID)

        do {
            let loaded = try await f8LoadFriendships(currentID)

            guard uid == currentID,
                  !Task.isCancelled else { return }

            relationships = loaded
            await loadBlockedContacts()

        } catch {
            self.error = error.localizedDescription
        }
    }

    private func perform(
        _ action: @escaping @MainActor () async throws -> String
    ) {

        guard !busy, !uid.isEmpty else { return }

        busy = true
        error = nil
        message = nil

        Task { @MainActor in

            defer { busy = false }

            do {
                let result = try await action()

                await loadFriends()

                showMessage(result)

            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    func searchUsers() {

        let name = searchText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !name.isEmpty else { return }

        perform { [self] in

            results = try await F8FriendsService.search(name: name, excluding: uid)

            searched = true

            return ""
        }
    }

    private func pairID(_ otherID: String) -> String {

        [uid, otherID].sorted().map {
            Data($0.utf8).base64EncodedString()
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: "+", with: "-")
        }
        .joined(separator: ".")
    }

    func sendRequest(to person: F8FriendPerson) {

        guard let user = session.currentUser,
              let senderID = user.id,
              senderID != person.id, !BlockList.shared.isBlocked(person.id) else { return }

        let id = pairID(person.id)

        let request = F8Friendship(
            id: id,
            memberIDs: [senderID, person.id],
            senderID: senderID,
            receiverID: person.id,
            senderName: user.fullName,
            receiverName: person.name,
            status: "pending",
            createdAt: .now
        )

        perform { [self] in

            if await BlockService().hasBlocked(userId: person.id, target: senderID) {
                return "User unavailable."
            }
            let existing = try await F8FriendsService.read(id)

            if existing.exists {
                return "Friend request already exists."
            }

            try await F8FriendsService.save(request)

            return "Friend request sent."
        }
    }

    func changeRequest(
        _ request: F8Friendship,
        accept: Bool
    ) {

        guard request.status == "pending",
              request.memberIDs.contains(uid) else { return }

        if accept && request.receiverID != uid {
            return
        }

        perform { [self] in

            if accept {

                try await F8FriendsService.update(request.id, fields: [
                    "status": "accepted"
                ])

                return "Friend request accepted."

            } else {

                try await F8FriendsService.delete(request.id)

                return "Request removed."
            }
        }
    }

    func manageFriend(
        _ friend: F8Friendship,
        block: Bool
    ) {

        guard friend.status == "accepted",
              friend.memberIDs.contains(uid) else { return }

        perform { [self] in

            if block {

                BlockList.shared.start(uid: uid)
                try await BlockList.shared.block(friend.otherID(for: uid))

                page = nil

                return "User blocked."

            } else {

                try await F8FriendsService.delete(friend.id)

                page = nil

                return "Friend removed."
            }
        }
    }

    func blockUser(_ person: F8FriendPerson) {
        guard !uid.isEmpty, uid != person.id else { return }

        perform { [self] in
            BlockList.shared.start(uid: uid)
            try await BlockList.shared.block(person.id)
            return "User blocked."
        }
    }

    func unblock(_ person: F8FriendPerson) {
        guard !uid.isEmpty else { return }

        perform { [self] in
            BlockList.shared.start(uid: uid)
            try await BlockList.shared.unblock(person.id)
            return "User unblocked."
        }
    }

}
