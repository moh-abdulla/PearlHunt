import Foundation
import UIKit
import FirebaseFirestore

// F10 · Community Events & Badges
// Hosts create free community events. An admin checks each one (Admin → Community events)
// before it appears in the community calendar, where Explorers can join it. Joining also adds
// them to the event's group chat (F6), so the host can message everyone at once.
//
// Firestore: `events/{eventId}`. Field names match the admin screens (AdminEventsView).
// To keep Firebase reads low, screens load once when they open and on pull to refresh.

nonisolated struct CommunityEvent: Identifiable, Hashable, Sendable {
    enum Status: String, Sendable {
        case pending, verified, changesRequested, rejected
    }

    var id: String
    var title: String
    var organizerId: String
    var organizerName: String
    var organizerCommunity: String
    var eventDate: Date
    var endDate: Date
    var meetingPoint: String
    var capacity: Int
    var details: String
    var photoURL: String
    var status: Status
    var adminNote: String
    var attendeeIds: [String]
    var attendeeNames: [String: String]
    var createdAt: Date

    init(id: String, data: [String: Any]) {
        self.id = id
        title = data["title"] as? String ?? "Community event"
        organizerId = data["organizerId"] as? String ?? ""
        organizerName = data["organizerName"] as? String ?? ""
        organizerCommunity = data["organizerCommunity"] as? String ?? ""
        eventDate = (data["eventDate"] as? Timestamp)?.dateValue() ?? .distantPast
        endDate = (data["endDate"] as? Timestamp)?.dateValue() ?? eventDate.addingTimeInterval(2 * 3600)
        meetingPoint = data["meetingPoint"] as? String ?? ""
        capacity = (data["capacity"] as? NSNumber)?.intValue ?? 0
        details = data["description"] as? String ?? ""
        let photo = data["photoURL"] as? String ?? ""
        photoURL = photo.isEmpty ? (data["proofImageURL"] as? String ?? "") : photo
        status = Status(rawValue: data["verificationStatus"] as? String ?? "") ?? .pending
        adminNote = data["adminNote"] as? String ?? ""
        attendeeIds = data["attendeeIds"] as? [String] ?? []
        attendeeNames = data["attendeeNames"] as? [String: String] ?? [:]
        createdAt = (data["createdAt"] as? Timestamp)?.dateValue() ?? .distantPast
    }

    var going: Int { attendeeIds.count }
    var spotsLeft: Int { max(0, capacity - going) }
    var isFull: Bool { capacity > 0 && going >= capacity }
    var isPast: Bool { endDate < .now }
    var isUpcoming: Bool { status == .verified && !isPast }

    var statusLabel: String {
        switch status {
        case .pending: "Pending"
        case .verified: isPast ? "Finished" : "Verified"
        case .changesRequested: "Changes asked"
        case .rejected: "Rejected"
        }
    }

    /// "Fri 20 Nov · 07:00 – 09:30"
    var whenText: String {
        let day = eventDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        let start = eventDate.formatted(date: .omitted, time: .shortened)
        let end = endDate.formatted(date: .omitted, time: .shortened)
        return "\(day) · \(start) – \(end)"
    }

    func isGoing(_ uid: String?) -> Bool {
        guard let uid else { return false }
        return attendeeIds.contains(uid)
    }
}

/// What the host types on "New community event".
nonisolated struct CommunityEventDraft: Sendable {
    var title = ""
    var eventDate = Calendar.current.date(byAdding: .day, value: 3, to: .now) ?? .now
    var durationMinutes = 120
    var meetingPoint = ""
    var capacity = 20
    var details = ""

    /// A new event starts with the host's defaults (Settings → Community).
    init() {
        let defaults = UserDefaults.standard
        let savedCapacity = defaults.integer(forKey: RoleSettingsKeys.hostDefaultCapacity)
        let savedDuration = defaults.integer(forKey: RoleSettingsKeys.hostDefaultDuration)
        if (2...500).contains(savedCapacity) { capacity = savedCapacity }
        if savedDuration >= 30 { durationMinutes = savedDuration }
    }

    init(event: CommunityEvent) {
        title = event.title
        eventDate = event.eventDate
        durationMinutes = max(30, Int(event.endDate.timeIntervalSince(event.eventDate) / 60))
        meetingPoint = event.meetingPoint
        capacity = event.capacity
        details = event.details
    }

    var trimmedTitle: String { title.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedPlace: String { meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines) }
    var trimmedDetails: String { details.trimmingCharacters(in: .whitespacesAndNewlines) }

    // Validation (prototype: CreateEventErrors)
    var titleError: String? { trimmedTitle.count < 3 ? "Give your event a name." : nil }
    var dateError: String? { eventDate <= .now ? "This date has already passed. Pick a future date." : nil }
    var placeError: String? { trimmedPlace.isEmpty ? "A public meeting point is required." : nil }
    var capacityError: String? { (2...500).contains(capacity) ? nil : "Capacity must be between 2 and 500." }
    var detailsError: String? { trimmedDetails.count < 10 ? "Tell people what to expect (at least 10 characters)." : nil }
    var isValid: Bool { [titleError, dateError, placeError, capacityError, detailsError].allSatisfy { $0 == nil } }
}

@MainActor
struct CommunityEventService {
    static let collection = "events"
    private var db: Firestore { Firestore.firestore() }
    private var events: CollectionReference { db.collection(Self.collection) }

    // MARK: Reading

    /// A host's own events (every status).
    func myEvents(hostId: String) async throws -> [CommunityEvent] {
        let snapshot = try await events.whereField("organizerId", isEqualTo: hostId).getDocuments()
        return snapshot.documents.map { CommunityEvent(id: $0.documentID, data: $0.data()) }
    }

    /// Verified events for the community calendar (upcoming only).
    func calendarEvents() async throws -> [CommunityEvent] {
        let snapshot = try await events.whereField("verificationStatus", isEqualTo: CommunityEvent.Status.verified.rawValue)
            .getDocuments()
        return snapshot.documents
            .map { CommunityEvent(id: $0.documentID, data: $0.data()) }
            .filter { !$0.isPast }
            .sorted { $0.eventDate < $1.eventDate }
    }

    func event(id: String) async throws -> CommunityEvent? {
        let snapshot = try await events.document(id).getDocument()
        guard let data = snapshot.data() else { return nil }
        return CommunityEvent(id: id, data: data)
    }

    // MARK: Host

    /// Sends a new event to the admin (status "pending").
    func create(_ draft: CommunityEventDraft, photo: UIImage?, hostId: String, hostName: String,
                community: String = "") async throws {
        let photoURL = try await upload(photo)
        let ref = events.document()
        try await ref.setData([
            "title": draft.trimmedTitle,
            "organizerId": hostId,
            "organizerName": hostName,
            "organizerCommunity": community,
            "eventDate": Timestamp(date: draft.eventDate),
            "endDate": Timestamp(date: draft.eventDate.addingTimeInterval(TimeInterval(draft.durationMinutes * 60))),
            "meetingPoint": draft.trimmedPlace,
            "publicMeetingPoint": true,
            "capacity": draft.capacity,
            "description": draft.trimmedDetails,
            "photoURL": photoURL ?? "",
            "proofImageURL": photoURL ?? "",
            "price": 0,
            "verificationStatus": CommunityEvent.Status.pending.rawValue,
            "attendeeIds": [String](),
            "attendeeNames": [String: String](),
            "createdAt": Timestamp(date: .now)
        ])
        // The event chat is made now (host only), so people who join are added to it straight
        // away and "Open event chat" works before the host has opened it themselves.
        _ = try? await ChatService().createEventChat(
            event: ChatEventInfo(eventId: ref.documentID, title: draft.trimmedTitle),
            hostId: hostId, hostName: hostName)
    }

    /// Edits an event and sends it back to the admin to check again.
    func update(_ event: CommunityEvent, with draft: CommunityEventDraft, photo: UIImage?) async throws {
        var fields: [String: Any] = [
            "title": draft.trimmedTitle,
            "eventDate": Timestamp(date: draft.eventDate),
            "endDate": Timestamp(date: draft.eventDate.addingTimeInterval(TimeInterval(draft.durationMinutes * 60))),
            "meetingPoint": draft.trimmedPlace,
            "capacity": draft.capacity,
            "description": draft.trimmedDetails,
            "price": 0,
            "verificationStatus": CommunityEvent.Status.pending.rawValue,
            "adminNote": FieldValue.delete(),
            "updatedAt": Timestamp(date: .now)
        ]
        if let photoURL = try await upload(photo) {
            fields["photoURL"] = photoURL
            fields["proofImageURL"] = photoURL
        }
        try await events.document(event.id).updateData(fields)
    }

    /// Cancels an event and tells everyone who joined.
    func cancel(_ event: CommunityEvent, hostName: String) async throws {
        try await events.document(event.id).delete()
        for uid in event.attendeeIds {
            try? await NotificationService().send(to: uid, kind: .event,
                                                  title: "“\(event.title)” was cancelled",
                                                  body: "\(hostName) cancelled this community event.")
        }
    }

    /// Opens the event's group chat (makes it the first time), with everyone who joined.
    func openChat(for event: CommunityEvent, hostId: String, hostName: String) async throws -> Conversation {
        let attendees = event.attendeeIds.map { ChatContact(id: $0, name: event.attendeeNames[$0] ?? "Member", photoURL: nil) }
        return try await ChatService().createEventChat(
            event: ChatEventInfo(eventId: event.id, title: event.title),
            hostId: hostId, hostName: hostName, attendees: attendees)
    }

    // MARK: Explorer

    func join(_ event: CommunityEvent, uid: String, name: String) async throws {
        try await events.document(event.id).updateData([
            "attendeeIds": FieldValue.arrayUnion([uid]),
            "attendeeNames.\(uid)": name
        ])
        // The event chat may not exist until the host opens it; they're added then.
        try? await ChatService().joinEventChat(eventId: event.id, uid: uid, name: name)
        try? await NotificationService().send(to: event.organizerId, kind: .event,
                                              title: "\(name) joined “\(event.title)”",
                                              body: "\(event.going + 1) of \(event.capacity) spots taken.")
    }

    func leave(_ event: CommunityEvent, uid: String) async throws {
        try await events.document(event.id).updateData([
            "attendeeIds": FieldValue.arrayRemove([uid]),
            "attendeeNames.\(uid)": FieldValue.delete()
        ])
        try? await ChatService().leaveGroup(conversationId: Conversation.eventChatId(eventId: event.id), uid: uid)
    }

    /// The event chat, if it exists and you're in it.
    func existingChat(for event: CommunityEvent) async -> Conversation? {
        let ref = db.collection(ChatCollections.conversations).document(Conversation.eventChatId(eventId: event.id))
        guard let snapshot = try? await ref.getDocument(), snapshot.exists,
              var conversation = try? snapshot.data(as: Conversation.self) else { return nil }
        conversation.id = snapshot.documentID
        return conversation
    }

    // MARK: Photo

    private func upload(_ image: UIImage?) async throws -> String? {
        guard let image, let data = ChatImageCompressor.jpegData(from: image) else { return nil }
        return try await ChatPhotoUploader().upload(jpegData: data,
                                                    cloudName: CloudinaryConfig.cloudName,
                                                    uploadPreset: CloudinaryConfig.uploadPreset,
                                                    folder: "pearlhunt/events")
    }
}

// MARK: - Host badges (worked out on the phone, no extra Firebase reads)

nonisolated struct HostBadge: Identifiable, Sendable {
    let id: String
    let name: String
    let howToEarn: String
    let systemImage: String
    let earned: Bool

    static func all(for events: [CommunityEvent]) -> [HostBadge] {
        let verified = events.filter { $0.status == .verified }
        let totalJoined = verified.reduce(0) { $0 + $1.going }
        let hadFullHouse = verified.contains { $0.isFull }
        let finished = verified.filter(\.isPast).count
        return [
            HostBadge(id: "firstEvent", name: "First Gathering", howToEarn: "Get your first event verified",
                      systemImage: "sparkles", earned: !verified.isEmpty),
            HostBadge(id: "crowd", name: "Crowd Gatherer", howToEarn: "25 people join your events",
                      systemImage: "person.3.fill", earned: totalJoined >= 25),
            HostBadge(id: "fullHouse", name: "Full House", howToEarn: "Fill every spot at an event",
                      systemImage: "checkmark.seal.fill", earned: hadFullHouse),
            HostBadge(id: "regular", name: "Community Builder", howToEarn: "Host 5 verified events",
                      systemImage: "building.2.fill", earned: verified.count >= 5),
            HostBadge(id: "veteran", name: "Seasoned Host", howToEarn: "Finish 3 events",
                      systemImage: "medal.fill", earned: finished >= 3)
        ]
    }
}
