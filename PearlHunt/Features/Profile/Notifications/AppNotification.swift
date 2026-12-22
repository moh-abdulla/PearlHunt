import Foundation
import FirebaseFirestore
import Observation

/// One in-app notification. Stored at `users/{uid}/notifications/{id}`.
/// Any feature can send one with `NotificationService().send(...)` — e.g. a booking confirmation (F4),
/// a new booking for a provider (F2/F4), a badge unlock, or being added to a group chat (F6).
nonisolated struct AppNotification: Identifiable, Codable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case friendRequest, friendAccepted, badge, booking, message, group, event, review, account, general
    }

    var id: String = ""
    var kind: Kind
    var title: String
    var body: String?
    var createdAt: Date
    var read: Bool

    enum CodingKeys: String, CodingKey {
        case kind, title, body, createdAt, read
    }

    var icon: String {
        switch kind {
        case .friendRequest, .friendAccepted: "person.badge.plus"
        case .badge: "rosette"
        case .booking: "calendar.badge.checkmark"
        case .message: "bubble.left"
        case .group: "person.2"
        case .event: "calendar"
        case .review: "star"
        case .account: "checkmark.shield"
        case .general: "bell"
        }
    }
}

nonisolated struct NotificationService {
    private func notifications(of uid: String) -> CollectionReference {
        Firestore.firestore().collection("users").document(uid).collection("notifications")
    }

    /// Sends a notification to someone.
    func send(to uid: String, kind: AppNotification.Kind, title: String, body: String? = nil) async throws {
        var data: [String: Any] = [
            "kind": kind.rawValue,
            "title": title,
            "createdAt": Timestamp(date: .now),
            "read": false
        ]
        if let body { data["body"] = body }
        try await notifications(of: uid).addDocument(data: data)
    }

    func listen(uid: String, onChange: @escaping @Sendable ([AppNotification]) -> Void) -> ListenerRegistration {
        notifications(of: uid)
            .order(by: "createdAt", descending: true)
            .limit(to: 100)
            .addSnapshotListener { snapshot, error in
                if let error {
                    print("[Notifications] listener error:", error.localizedDescription)
                    return
                }
                let items: [AppNotification] = snapshot?.documents.compactMap { doc in
                    guard var item = try? doc.data(as: AppNotification.self) else { return nil }
                    item.id = doc.documentID
                    return item
                } ?? []
                onChange(items)
            }
    }

    func markAllRead(uid: String, ids: [String]) async throws {
        guard !ids.isEmpty else { return }
        let batch = Firestore.firestore().batch()
        for id in ids {
            batch.updateData(["read": true], forDocument: notifications(of: uid).document(id))
        }
        try await batch.commit()
    }

    func delete(uid: String, id: String) async throws {
        try await notifications(of: uid).document(id).delete()
    }
}

/// Live list of the signed-in user's notifications.
@MainActor
@Observable
final class NotificationsStore {
    private(set) var items: [AppNotification] = []
    private(set) var isLoading = true

    private let service = NotificationService()
    @ObservationIgnored private var listener: ListenerRegistration?
    @ObservationIgnored private var uid: String?

    var unreadCount: Int { items.filter { !$0.read }.count }

    func start(uid: String) {
        guard self.uid != uid else { return }
        listener?.remove()
        self.uid = uid
        listener = service.listen(uid: uid) { [weak self] items in
            guard let self else { return }
            Task { @MainActor in
                self.items = items
                self.isLoading = false
            }
        }
    }

    func stop() {
        listener?.remove()
        listener = nil
        uid = nil
    }

    func markAllRead() async {
        guard let uid else { return }
        let ids = items.filter { !$0.read }.map(\.id)
        try? await service.markAllRead(uid: uid, ids: ids)
    }

    func delete(_ item: AppNotification) async {
        guard let uid else { return }
        try? await service.delete(uid: uid, id: item.id)
    }
}
