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
        relationships.filter { $0.status == "accepted" }
    }

    var received: [F8Friendship] {
        relationships.filter {
            $0.status == "pending" && $0.receiverID == uid
        }
    }

    var sent: [F8Friendship] {
        relationships.filter {
            $0.status == "pending" && $0.senderID == uid
        }
    }

    var blocked: [F8Friendship] {
        relationships.filter {
            $0.status == "blocked" && $0.blockedBy == uid
        }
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

        do {
            let loaded = try await f8LoadFriendships(currentID)

            guard uid == currentID,
                  !Task.isCancelled else { return }

            relationships = loaded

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
              senderID != person.id else { return }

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

                try await F8FriendsService.update(friend.id, fields: [
                    "status": "blocked",
                    "blockedBy": uid,
                    "statusBeforeBlock": friend.status
                ])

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

        guard let user = session.currentUser,
              let currentID = user.id,
              currentID != person.id else { return }

        let id = pairID(person.id)

        perform { [self] in

            let snapshot = try await F8FriendsService.read(id)

            if snapshot.exists {

                let relationship = try snapshot.data(
                    as: F8Friendship.self
                )

                guard relationship.memberIDs.contains(currentID),
                      relationship.memberIDs.contains(person.id),
                      ["accepted", "pending"].contains(relationship.status)
                else {
                    return "User unavailable."
                }

                try await F8FriendsService.update(id, fields: [
                    "status": "blocked",
                    "blockedBy": currentID,
                    "statusBeforeBlock": relationship.status
                ])

            } else {

                let relationship = F8Friendship(
                    id: id,
                    memberIDs: [currentID, person.id],
                    senderID: currentID,
                    receiverID: person.id,
                    senderName: user.fullName,
                    receiverName: person.name,
                    status: "blocked",
                    createdAt: .now,
                    blockedBy: currentID,
                    statusBeforeBlock: "none"
                )

                try await F8FriendsService.save(relationship)
            }

            return "User blocked."
        }
    }

    func unblock(_ relationship: F8Friendship) {

        guard relationship.blockedBy == uid else { return }

        perform { [self] in

            let previousStatus = relationship.statusBeforeBlock ?? "accepted"

            if previousStatus == "accepted" || previousStatus == "pending" {

                try await F8FriendsService.update(relationship.id, fields: [
                    "status": previousStatus,
                    "blockedBy": FieldValue.delete(),
                    "statusBeforeBlock": FieldValue.delete()
                ])

            } else {

                try await F8FriendsService.delete(relationship.id)
            }

            return "User unblocked."
        }
    }
}
