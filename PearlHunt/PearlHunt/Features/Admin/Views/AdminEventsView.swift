import SwiftUI
import FirebaseFirestore

// F10 · Admin — Community event verification.
// Hosts send free community events (`events`, verificationStatus "pending"). The admin checks each
// one against a checklist, then verifies it (it appears in the community calendar), asks for
// changes, or rejects it. Every decision gives the host a reason and is saved in the audit log.
//
// Event fields (same names as the host side): title, organizerId, organizerName, eventDate,
// meetingPoint, capacity, description, proofImageURL / photoURL, price, verificationStatus,
// adminNote, attendeeIds, createdAt.

struct AdminEvent: Identifiable, Hashable {
    let id: String
    let title: String
    let organizerId: String
    let organizerName: String
    let status: String
    let eventDate: Date?
    let meetingPoint: String
    let capacity: Int?
    let details: String
    let photoURL: String
    let price: Double
    let adminNote: String
    let attendeeCount: Int
    let createdAt: Date?

    init(id: String, data: [String: Any]) {
        self.id = id
        title = data.adminString("title").isEmpty ? "Untitled event" : data.adminString("title")
        organizerId = data.adminString("organizerId")
        organizerName = data.adminString("organizerName")
        status = data.adminString("verificationStatus").isEmpty ? "pending" : data.adminString("verificationStatus")
        eventDate = data.adminDate("eventDate")
        meetingPoint = data.adminString("meetingPoint")
        capacity = data.adminInt("capacity")
        details = data.adminString("description")
        let proof = data.adminString("proofImageURL")
        photoURL = proof.isEmpty ? data.adminString("photoURL") : proof
        price = (data["price"] as? NSNumber)?.doubleValue ?? 0
        adminNote = data.adminString("adminNote")
        attendeeCount = (data["attendeeIds"] as? [String])?.count ?? 0
        createdAt = data.adminDate("createdAt")
    }

    var statusLabel: String {
        switch status {
        case "verified": "Verified"
        case "rejected": "Rejected"
        case "changesRequested": "Changes asked"
        default: "Pending"
        }
    }

    var statusTone: AdminPill.Tone {
        switch status {
        case "verified": .success
        case "rejected": .brand
        default: .warning
        }
    }
}

struct AdminEventsView: View {
    @State private var events: [AdminEvent] = []
    @State private var filter = "pending"
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?

    private var shown: [AdminEvent] {
        events.filter { filter == "pending" ? ($0.status == "pending") : $0.status == filter }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Picker("Status", selection: $filter) {
                    Text("Pending (\(events.filter { $0.status == "pending" }.count))").tag("pending")
                    Text("Verified").tag("verified")
                    Text("Changes").tag("changesRequested")
                    Text("Rejected").tag("rejected")
                }
                .pickerStyle(.segmented)

                if let errorMessage {
                    AdminLoadError(message: errorMessage) { Task { await load() } }
                } else if isLoading && !loaded {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                } else if shown.isEmpty {
                    ContentUnavailableView(filter == "pending" ? "No events to check" : "Nothing here",
                                           systemImage: "calendar.badge.checkmark",
                                           description: Text("Events sent by community hosts appear here."))
                        .padding(.top, PHSpacing.l)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, event in
                            if index > 0 { Divider().overlay(Color.phLine) }
                            NavigationLink {
                                AdminVerifyEventView(event: event) { updated in
                                    if let i = events.firstIndex(where: { $0.id == updated.id }) { events[i] = updated }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    AdminIcon(systemImage: "calendar")
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(event.title).font(.phHeadline).foregroundStyle(Color.phInk)
                                        Text([event.organizerName.isEmpty ? nil : event.organizerName,
                                              event.eventDate?.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute())]
                                                .compactMap { $0 }.joined(separator: " · "))
                                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                                    }
                                    Spacer()
                                    AdminPill(text: event.statusLabel, tone: event.statusTone)
                                }
                                .padding(PHSpacing.m)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .phCard(padding: 0)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Community events")
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let snapshot = try await AdminService.db.collection(AdminCollections.events).getDocuments()
            events = snapshot.documents
                .map { AdminEvent(id: $0.documentID, data: $0.data()) }
                .sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load events. \(error.localizedDescription)"
        }
    }
}

// MARK: - Check one event

struct AdminVerifyEventView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    let event: AdminEvent
    var onDecided: (AdminEvent) -> Void = { _ in }

    @State private var isFree = false
    @State private var hasPublicPlace = false
    @State private var isFuture = false
    @State private var isAppropriate = false
    @State private var note = ""
    @State private var hostVerifiedCount: Int?
    @State private var showReject = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var allChecked: Bool { isFree && hasPublicPlace && isFuture && isAppropriate }
    private var trimmedNote: String { note.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isPending: Bool { event.status == "pending" }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                AdminRemoteImage(url: event.photoURL, height: 150, placeholderSymbol: "calendar")

                VStack(alignment: .leading, spacing: 6) {
                    Text(event.title).font(.phTitle1).foregroundStyle(Color.phInk)
                    if let date = event.eventDate {
                        Label(date.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute()), systemImage: "calendar")
                            .font(.phSubhead).foregroundStyle(Color.phInk2)
                    }
                    if !event.meetingPoint.isEmpty {
                        Label(event.meetingPoint, systemImage: "mappin.and.ellipse")
                            .font(.phSubhead).foregroundStyle(Color.phInk2)
                    }
                    if let capacity = event.capacity {
                        Label("Up to \(capacity) people · \(event.price == 0 ? "Free" : "BHD \(event.price)")", systemImage: "person.2")
                            .font(.phSubhead).foregroundStyle(Color.phInk2)
                    }
                }

                // The host
                HStack(spacing: 12) {
                    ChatAvatar(name: event.organizerName.isEmpty ? "Host" : event.organizerName, seed: event.organizerId, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.organizerName.isEmpty ? "Community host" : event.organizerName).font(.phHeadline)
                        Text(hostVerifiedCount.map { "\($0) verified event\($0 == 1 ? "" : "s")" } ?? "Community host")
                            .font(.phFootnote).foregroundStyle(Color.phSuccess)
                    }
                    Spacer()
                    if !event.organizerId.isEmpty {
                        NavigationLink {
                            AdminUserDetailView(userId: event.organizerId, initial: nil)
                        } label: {
                            Text("View").font(.phSubhead.weight(.semibold))
                        }
                    }
                }
                .phCard()

                if !event.details.isEmpty {
                    Text(event.details).font(.phBody).foregroundStyle(Color.phInk)
                }

                if !isPending {
                    VStack(alignment: .leading, spacing: 4) {
                        AdminPill(text: event.statusLabel, tone: event.statusTone)
                        if !event.adminNote.isEmpty {
                            Text("Note to host: \(event.adminNote)").font(.phSubhead).foregroundStyle(Color.phInk2)
                        }
                        if event.status == "verified" {
                            Text("\(event.attendeeCount) going").font(.phSubhead).foregroundStyle(Color.phInk2)
                        }
                    }
                }

                if isPending {
                    Text("VERIFICATION CHECKLIST").phOverline()
                    VStack(spacing: 0) {
                        checkRow("Free to attend", hint: event.price == 0 ? nil : "The host set a price", isOn: $isFree)
                        Divider().overlay(Color.phLine)
                        checkRow(event.meetingPoint.isEmpty ? "Public meeting point" : "Public meeting point (\(event.meetingPoint))",
                                 hint: event.meetingPoint.isEmpty ? "No meeting point given" : nil, isOn: $hasPublicPlace)
                        Divider().overlay(Color.phLine)
                        checkRow("Date is in the future",
                                 hint: (event.eventDate ?? .distantPast) > .now ? nil : "This date has already passed", isOn: $isFuture)
                        Divider().overlay(Color.phLine)
                        checkRow("Description and photo are appropriate", hint: nil, isOn: $isAppropriate)
                    }
                    .phCard(padding: 0)

                    Text("Note to host").font(.phSubhead.weight(.semibold))
                    TextField("e.g. Please add an age limit", text: $note, axis: .vertical)
                        .lineLimit(2...5)
                        .padding(PHSpacing.s)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).stroke(Color.phLine))
                    Text("Optional when verifying. Needed to ask for changes.")
                        .font(.phFootnote).foregroundStyle(Color.phInk2)

                    Button("Reject event", role: .destructive) { showReject = true }
                        .font(.phSubhead.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(event.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { AdminPill(text: event.statusLabel, tone: event.statusTone) }
        }
        .safeAreaInset(edge: .bottom) {
            if isPending {
                HStack(spacing: 12) {
                    PHButton("Request changes", kind: .secondary) {
                        Task { await decide(status: "changesRequested", action: .eventChangesRequested, reason: trimmedNote) }
                    }
                    .disabled(trimmedNote.isEmpty)
                    PHButton("Verify & publish", isLoading: isSaving) {
                        Task { await decide(status: "verified", action: .eventVerified, reason: trimmedNote) }
                    }
                    .disabled(!allChecked)
                }
                .disabled(isSaving)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.s)
                .background(Color.phBackground)
            }
        }
        .sheet(isPresented: $showReject) {
            AdminReasonSheet(title: "Reject event",
                             message: "“\(event.title)” won't be published. The host sees your reason.",
                             actionTitle: "Reject",
                             placeholder: "e.g. Private homes can't be meeting points") { reason in
                try await save(status: "rejected", action: .eventRejected, reason: reason)
            }
        }
        .task { await prefill() }
    }

    private func checkRow(_ title: String, hint: String?, isOn: Binding<Bool>) -> some View {
        Button { isOn.wrappedValue.toggle() } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk)
                        .multilineTextAlignment(.leading)
                    if let hint {
                        Label(hint, systemImage: "exclamationmark.triangle.fill")
                            .font(.phCaption).foregroundStyle(Color.phWarning)
                    }
                }
                Spacer()
                Image(systemName: isOn.wrappedValue ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isOn.wrappedValue ? Color.phBrand : Color.phInk3)
            }
            .padding(PHSpacing.m)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
    }

    /// Ticks the items the app can check by itself; the admin still confirms each one.
    private func prefill() async {
        isFree = event.price == 0
        hasPublicPlace = !event.meetingPoint.isEmpty
        isFuture = (event.eventDate ?? .distantPast) > .now
        guard !event.organizerId.isEmpty else { return }
        hostVerifiedCount = try? await AdminService.count(
            AdminService.db.collection(AdminCollections.events)
                .whereField("organizerId", isEqualTo: event.organizerId)
                .whereField("verificationStatus", isEqualTo: "verified"))
    }

    private func decide(status: String, action: AdminAction, reason: String) async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await save(status: status, action: action, reason: reason)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func save(status: String, action: AdminAction, reason: String) async throws {
        let admin = try AdminService.requireAdmin(session)
        let batch = AdminService.db.batch()
        var fields: [String: Any] = [
            "verificationStatus": status,
            "reviewedAt": Timestamp(date: .now),
            "reviewedBy": admin.id
        ]
        fields["adminNote"] = reason.isEmpty ? FieldValue.delete() : reason
        batch.updateData(fields, forDocument: AdminService.db.collection(AdminCollections.events).document(event.id))
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: action,
                           targetId: event.id, targetName: event.title, reason: reason)
        try await batch.commit()

        let title: String = switch status {
        case "verified": "“\(event.title)” is live in the community calendar"
        case "changesRequested": "“\(event.title)” needs a few changes"
        default: "“\(event.title)” wasn't approved"
        }
        await AdminService.notify(event.organizerId, kind: .event, title: title,
                                  body: reason.isEmpty ? "People can now find and join your event." : reason)

        var data: [String: Any] = ["title": event.title, "organizerId": event.organizerId,
                                   "organizerName": event.organizerName, "verificationStatus": status,
                                   "meetingPoint": event.meetingPoint, "description": event.details,
                                   "proofImageURL": event.photoURL, "price": event.price, "adminNote": reason]
        if let date = event.eventDate { data["eventDate"] = Timestamp(date: date) }
        if let capacity = event.capacity { data["capacity"] = capacity }
        if let created = event.createdAt { data["createdAt"] = Timestamp(date: created) }
        onDecided(AdminEvent(id: event.id, data: data))
        dismiss()
    }
}
