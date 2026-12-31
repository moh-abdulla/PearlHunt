import SwiftUI
import PhotosUI
import FirebaseFirestore

private struct CommunityEventRow: Identifiable {
    let id: String
    let title: String
    let hostID: String
    let status: String
    let date: Date?
    let meetingPoint: String
    let capacity: Int?
    let description: String
    let attendeeIDs: [String]
    let note: String

    init(_ document: QueryDocumentSnapshot) {
        let data = document.data()
        id = document.documentID
        title = data["title"] as? String ?? "Untitled event"
        hostID = data["organizerId"] as? String ?? ""
        status = data["verificationStatus"] as? String ?? "pending"
        date = (data["eventDate"] as? Timestamp)?.dateValue()
        meetingPoint = data["meetingPoint"] as? String ?? ""
        capacity = data["capacity"] as? Int
        description = data["description"] as? String ?? ""
        attendeeIDs = data["attendeeIds"] as? [String] ?? []
        note = data["adminNote"] as? String ?? ""
    }
}

struct CommunityEventsHomeView: View {
    @Environment(SessionStore.self) private var session
    @State private var events: [CommunityEventRow] = []
    @State private var showForm = false
    @State private var loading = false
    @State private var error: String?

    private var upcoming: [CommunityEventRow] {
        events.filter { $0.status == "verified" && ($0.date ?? .distantPast) >= .now }
    }
    private var pending: [CommunityEventRow] { events.filter { $0.status == "pending" } }
    private var other: [CommunityEventRow] { events.filter { row in row.status != "pending" && !upcoming.contains(where: { event in event.id == row.id }) } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.l) {
                    if let error { eventError(error) }
                    if loading { ProgressView().frame(maxWidth: .infinity) }
                    HStack(spacing: PHSpacing.s) {
                        stat(upcoming.count, "Upcoming")
                        stat(upcoming.reduce(0) { $0 + $1.attendeeIDs.count }, "Attendees")
                        stat(pending.count, "Pending")
                    }
                    Button {
                        showForm = true
                    } label: {
                        Text("Create community event").font(.headline).frame(maxWidth: .infinity).padding(9)
                    }.buttonStyle(.borderedProminent).tint(.phBrand)
                    eventSection("Upcoming", items: upcoming, empty: "No upcoming verified events.")
                    eventSection("Waiting for admin", items: pending, empty: "No submissions awaiting approval.")
                    if !other.isEmpty { eventSection("Past and rejected", items: other, empty: "") }
                    NavigationLink { CommunityEventsCalendarView() } label: {
                        shortcut("Community events calendar", icon: "calendar")
                    }.buttonStyle(.plain)
                    NavigationLink { MyBadgesView() } label: {
                        shortcut("My badges", icon: "rosette")
                    }.buttonStyle(.plain)
                }.padding(PHSpacing.l)
            }
            .navigationTitle("My events")
            .phScreenBackground()
            .task(id: session.currentUser?.id) { await load() }
            .refreshable { await load() }
            .sheet(isPresented: $showForm, onDismiss: { Task { await load() } }) { CommunityEventForm() }
        }
        .tint(.phBrand)
    }

    private func shortcut(_ title: String, icon: String) -> some View {
        HStack {
            Image(systemName: icon).foregroundStyle(Color.phBrand)
            Text(title).font(.headline).foregroundStyle(Color.phInk)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Color.phInk3)
        }.phCard()
    }

    private func stat(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value.formatted()).font(.title.bold()).foregroundStyle(Color.phInk)
            Text(label).font(.caption.weight(.semibold)).foregroundStyle(Color.phInk2)
        }.frame(maxWidth: .infinity, minHeight: 60).phCard(padding: 10)
    }

    private func eventSection(_ title: String, items: [CommunityEventRow], empty: String) -> some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            Text(title).font(.title3.bold())
            if items.isEmpty { Text(empty).font(.subheadline).foregroundStyle(Color.phInk2) }
            ForEach(items) { event in CommunityEventCard(event: event) }
        }
    }

    private func load() async {
        events = []; error = nil
        guard let uid = session.currentUser?.id else { return }
        loading = true; defer { loading = false }
        do {
            let snapshot = try await Firestore.firestore().collection(FirestoreCollections.events)
                .whereField("organizerId", isEqualTo: uid).getDocuments()
            guard session.currentUser?.id == uid else { return }
            events = snapshot.documents.map(CommunityEventRow.init).sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
        } catch { self.error = error.localizedDescription }
    }
}

private struct CommunityEventForm: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var eventDate = Date().addingTimeInterval(86_400)
    @State private var meetingPoint = ""
    @State private var publicLocation = false
    @State private var capacity = "40"
    @State private var description = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var proofImage: UIImage?
    @State private var saving = false
    @State private var error: String?

    private var valid: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        eventDate > .now && !meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        publicLocation && (Int(capacity) ?? 0) > 0 && !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Community events are free and checked by an admin before publication.")
                        .font(.subheadline).foregroundStyle(Color.phInk2)
                }
                Section("Event details") {
                    TextField("Event name", text: $title)
                    DatePicker("Date and time", selection: $eventDate, displayedComponents: [.date, .hourAndMinute])
                    if eventDate <= .now { Label("Pick a future date.", systemImage: "exclamationmark.triangle").foregroundStyle(Color.phBrand) }
                    TextField("Public meeting point", text: $meetingPoint)
                    Toggle("This is a public meeting place", isOn: $publicLocation)
                    TextField("Capacity", text: $capacity).keyboardType(.numberPad)
                    Label("Free", systemImage: "lock")
                    TextField("Description", text: $description, axis: .vertical).lineLimit(4...8)
                }
                Section("Proof image (optional)") {
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label(proofImage == nil ? "Select proof image" : "Change proof image", systemImage: "photo.on.rectangle")
                    }
                    if let proofImage {
                        Image(uiImage: proofImage).resizable().scaledToFit().frame(maxHeight: 180)
                        Button("Remove image", role: .destructive) { self.proofImage = nil; selectedPhoto = nil }
                    }
                }
                if let error { Text(error).foregroundStyle(Color.phBrand) }
                Section {
                    Button(saving ? "Submitting…" : "Submit for verification") { Task { await submit() } }
                        .disabled(!valid || saving)
                }
            }
            .navigationTitle("New community event")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) } }
            .interactiveDismissDisabled(saving)
            .task(id: selectedPhoto) {
                guard let selectedPhoto else { return }
                do {
                    if let data = try await selectedPhoto.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                        guard !Task.isCancelled else { return }
                        proofImage = image
                    }
                } catch { self.error = error.localizedDescription }
            }
        }.tint(.phBrand)
    }

    private func submit() async {
        guard valid, let count = Int(capacity), let user = session.currentUser, user.role == .host, let uid = user.id else {
            error = "A host account and valid event details are required."
            return
        }
        saving = true; error = nil; defer { saving = false }
        do {
            var proofURL = ""
            if let proofImage { proofURL = try await uploadEventProof(image: proofImage) }
            let ref = Firestore.firestore().collection(FirestoreCollections.events).document()
            try await ref.setData(["id": ref.documentID, "title": title.trimmingCharacters(in: .whitespacesAndNewlines),
                                   "organizerId": uid, "verificationStatus": "pending", "proofImageURL": proofURL,
                                   "createdAt": FieldValue.serverTimestamp(), "eventDate": Timestamp(date: eventDate),
                                   "meetingPoint": meetingPoint.trimmingCharacters(in: .whitespacesAndNewlines),
                                   "publicMeetingPoint": publicLocation, "capacity": count, "price": 0,
                                   "description": description.trimmingCharacters(in: .whitespacesAndNewlines), "attendeeIds": [String]()])
            dismiss()
        } catch { self.error = error.localizedDescription }
    }
}

struct CommunityEventsCalendarView: View {
    @Environment(SessionStore.self) private var session
    @State private var events: [CommunityEventRow] = []
    @State private var date = Date()
    @State private var error: String?
    @State private var loading = false
    @State private var saving = false

    private var selectedEvents: [CommunityEventRow] {
        events.filter { event in
            guard let eventDate = event.date else { return false }
            return Calendar.current.isDate(eventDate, inSameDayAs: date)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                DatePicker("Event date", selection: $date, displayedComponents: .date)
                    .datePickerStyle(.graphical).tint(.phBrand).phCard()
                Text(date.formatted(.dateTime.weekday().day().month())).font(.title3.bold())
                if let error { eventError(error) }
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if selectedEvents.isEmpty && !loading { ContentUnavailableView("No events on this day", systemImage: "calendar") }
                ForEach(selectedEvents) { event in
                    VStack(alignment: .leading, spacing: 8) {
                        CommunityEventCard(event: event)
                        if let uid = session.currentUser?.id, uid != event.hostID, let capacity = event.capacity,
                           let date = event.date, date > .now {
                            let joined = event.attendeeIDs.contains(uid)
                            Button(joined ? "Leave event" : (event.attendeeIDs.count >= capacity ? "Event full" : "Join free event")) {
                                Task { await changeAttendance(event, joined: !joined) }
                            }.buttonStyle(.borderedProminent).tint(.phBrand)
                                .disabled(saving || (!joined && event.attendeeIDs.count >= capacity))
                        }
                    }
                }
            }.padding(PHSpacing.l)
        }.navigationTitle("Community events").phScreenBackground()
            .task { await load() }.refreshable { await load() }
    }

    private func load() async {
        loading = true; error = nil; defer { loading = false }
        do {
            let snapshot = try await Firestore.firestore().collection(FirestoreCollections.events)
                .whereField("verificationStatus", isEqualTo: "verified").getDocuments()
            events = snapshot.documents.map(CommunityEventRow.init).sorted { ($0.date ?? .distantFuture) < ($1.date ?? .distantFuture) }
        } catch { self.error = error.localizedDescription }
    }

    private func changeAttendance(_ event: CommunityEventRow, joined: Bool) async {
        guard !saving, let uid = session.currentUser?.id else { return }
        saving = true; defer { saving = false }
        do {
            let db = Firestore.firestore()
            let ref = db.collection(FirestoreCollections.events).document(event.id)
            _ = try await db.runTransaction { transaction, errorPointer in
                do {
                    let snapshot = try transaction.getDocument(ref)
                    let data = snapshot.data() ?? [:]
                    guard data["verificationStatus"] as? String == "verified",
                          let start = (data["eventDate"] as? Timestamp)?.dateValue(), start > Date(),
                          let capacity = data["capacity"] as? Int, capacity > 0,
                          data["organizerId"] as? String != uid else {
                        throw NSError(domain: "CommunityEvent", code: 1, userInfo: [NSLocalizedDescriptionKey: "This event is no longer available."])
                    }
                    var attendees = data["attendeeIds"] as? [String] ?? []
                    if joined {
                        if !attendees.contains(uid) {
                            guard attendees.count < capacity else {
                                throw NSError(domain: "CommunityEvent", code: 2, userInfo: [NSLocalizedDescriptionKey: "This event is full."])
                            }
                            attendees.append(uid)
                        }
                    } else { attendees.removeAll { $0 == uid } }
                    transaction.updateData(["attendeeIds": attendees], forDocument: ref)
                    return nil
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }
            await load()
        } catch { self.error = error.localizedDescription }
    }
}

private struct CommunityEventCard: View {
    let event: CommunityEventRow
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "calendar.badge.checkmark").font(.title2).foregroundStyle(Color.phTeal)
                    .frame(width: 50, height: 50).background(Color.phTealTint, in: RoundedRectangle(cornerRadius: PHRadius.m))
                VStack(alignment: .leading, spacing: 5) {
                    Text(event.title).font(.headline)
                    if let date = event.date { Label(date.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar").font(.caption).foregroundStyle(Color.phInk2) }
                    if let capacity = event.capacity { Label("\(event.attendeeIDs.count) / \(capacity) going", systemImage: "person.2").font(.caption).foregroundStyle(Color.phInk2) }
                    if !event.meetingPoint.isEmpty { Label(event.meetingPoint, systemImage: "mappin").font(.caption).foregroundStyle(Color.phInk2) }
                }
                Spacer()
                Text(event.status.capitalized).font(.caption.bold())
                    .foregroundStyle(event.status == "verified" ? Color.phSuccess : event.status == "rejected" ? Color.phBrand : Color.phWarning)
                    .padding(6).background(event.status == "verified" ? Color.phSuccessTint : event.status == "rejected" ? Color.phBrandTint : Color.phWarningTint, in: RoundedRectangle(cornerRadius: 8))
            }
            if !event.description.isEmpty { Text(event.description).font(.subheadline) }
            if !event.note.isEmpty && event.status == "rejected" { Text("Reason: \(event.note)").font(.caption).foregroundStyle(Color.phBrand) }
        }.frame(maxWidth: .infinity, alignment: .leading).phCard()
    }
}

private func eventError(_ message: String) -> some View {
    Text(message).font(.footnote).foregroundStyle(Color.phBrand).frame(maxWidth: .infinity, alignment: .leading).phCard()
}

#Preview { CommunityEventsHomeView().environment(SessionStore()) }
