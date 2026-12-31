import SwiftUI
import FirebaseFirestore

enum AdminStartPage { case dashboard, listings, log }

struct AdminHomeView: View {
    var startPage: AdminStartPage = .dashboard
    @Environment(SessionStore.self) private var session
    @State private var confirmSignOut = false

    @Environment(ReviewsStore.self) private var reviewsStore
    @State private var userCount = 0
    @State private var suspendedCount = 0
    @State private var openListingReports = 0
    @State private var events: [AdminEventRow] = []
    @State private var listings: [Listing] = []
    @State private var badges: [SimpleBadge] = []
    @State private var logs: [AdminLogRow] = []
    @State private var loadErrors: [String: String] = [:]
    @State private var loadedSections: Set<String> = []
    @State private var isLoading = false
    @State private var eventFilter = "pending"
    @State private var listingCategory = "All categories"
    @State private var decision: AdminDecision?
    @State private var badgeDraft: AdminBadgeDraft?

    private let columns = [GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            Group {
                switch startPage {
                case .dashboard: dashboard
                case .listings: listingQueue
                case .log: auditHistory
                }
            }
            .task { await refresh() }
            .sheet(item: $decision) { item in
                AdminDecisionSheet(decision: item) { reason in
                    try await applyDecision(item, reason: reason)
                }
            }
            .sheet(item: $badgeDraft) { draft in
                AdminBadgeEditor(draft: draft) { name, description in
                    try await saveBadge(draft, name: name, description: description)
                }
            }
        }
        .tint(.phBrand)
    }

    private var dashboard: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.l) {
                    if isLoading && loadedSections.isEmpty {
                        ProgressView("Loading dashboard…")
                            .frame(maxWidth: .infinity)
                    }
                    LazyVGrid(columns: columns, spacing: PHSpacing.s) {
                        metric(count: listings.count, section: "Listings", label: "Pending listings", tint: .phWarning)
                        metric(count: openListingReports + reviewsStore.reportedReviews.reduce(0) { $0 + $1.reviewReportCount + $1.replyReportCount }, section: "Reports", label: "Open reports", tint: .phBrand)
                        metric(count: userCount, section: "Users", label: "Active profiles", tint: .phInk)
                        metric(count: suspendedCount, section: "Users", label: "Marked suspended", tint: .phInk)
                    }

                    Text("NEEDS ATTENTION")
                        .font(.caption.bold())
                        .foregroundStyle(Color.phInk2)
                    attentionCard

                    VStack(spacing: 0) {
                        NavigationLink { listingQueue } label: {
                            menuRow("Pending listings", icon: "list.bullet.rectangle", count: listings.count)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { eventQueue } label: {
                            menuRow("Community events", icon: "calendar", count: pendingEvents.count)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminUserDirectoryView(approvalsOnly: true, embedded: true) } label: {
                            menuRow("Account approvals", icon: "person.badge.clock", count: nil)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminCategoriesView() } label: {
                            menuRow("Categories", icon: "square.grid.2x2", count: nil)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { badgeCatalog } label: {
                            menuRow("Badges", icon: "rosette", count: nil)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminBadgeAwardsView() } label: {
                            menuRow("Award / revoke badges", icon: "medal", count: nil)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { auditHistory } label: {
                            menuRow("Audit log", icon: "doc.text", count: nil)
                        }
                    }
                    .buttonStyle(.plain)
                    .phCard(padding: 0)

                    if !loadErrors.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(loadErrors.keys.sorted(), id: \.self) { key in
                                Text("\(key): \(loadErrors[key] ?? "")")
                                    .font(.caption)
                                    .foregroundStyle(Color.phBrand)
                            }
                        }
                        .phCard()
                    }

                    // Admins have no Account tab, so signing out lives here (needed to switch demo accounts).
                    if let user = session.currentUser {
                        VStack(spacing: PHSpacing.s) {
                            Text("Signed in as \(user.email) · \(user.role.displayName)")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                                .multilineTextAlignment(.center)
                            PHButton("Log out", kind: .secondary) { confirmSignOut = true }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, PHSpacing.s)
                    }
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .alert("Log out of PearlHunt?", isPresented: $confirmSignOut) {
                Button("Cancel", role: .cancel) {}
                Button("Log out", role: .destructive) { session.signOut() }
            } message: {
                Text("You'll need your email and password to log back in.")
            }
            .navigationTitle("Dashboard")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await refresh() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isLoading)
                    .accessibilityLabel("Refresh dashboard")
                }
            }
            .refreshable { await refresh() }
    }

    private var pendingEvents: [AdminEventRow] {
        events.filter { $0.status == "pending" }
    }

    private var attentionCard: some View {
        VStack(spacing: 0) {
            if !listings.isEmpty {
                NavigationLink { listingQueue } label: {
                    HStack(spacing: 12) {
                        iconCircle("storefront")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(listings.first?.title ?? "Pending listing").font(.headline)
                            Text("\(listings.count) awaiting review")
                                .font(.subheadline).foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                        statusPill("Listing", color: .phWarning, background: .phWarningTint)
                    }
                    .padding(PHSpacing.m)
                }
            }
            if !listings.isEmpty && !pendingEvents.isEmpty {
                Divider().overlay(Color.phLine)
            }
            if !pendingEvents.isEmpty {
                NavigationLink { eventQueue } label: {
                    HStack(spacing: 12) {
                        iconCircle("calendar.badge.clock")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(pendingEvents.first?.title ?? "Pending event").font(.headline)
                            Text("\(pendingEvents.count) awaiting verification")
                                .font(.subheadline).foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                        statusPill("Event", color: .phBrand, background: .phBrandTint)
                    }
                    .padding(PHSpacing.m)
                }
            }
            if listings.isEmpty && pendingEvents.isEmpty {
                Label(loadedSections.contains("Listings") && loadedSections.contains("Events") && loadErrors["Listings"] == nil && loadErrors["Events"] == nil ? "No pending approvals" : "Approval queues unavailable", systemImage: "checkmark.seal")
                    .font(.subheadline)
                    .foregroundStyle(Color.phInk2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(PHSpacing.m)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.phInk)
        .phCard(padding: 0)
    }

    private func metric(count: Int, section: String, label: String, tint: Color) -> some View {
        VStack(spacing: 6) {
            Text(loadedSections.contains(section) && loadErrors[section] == nil ? count.formatted() : "—")
                .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                .foregroundStyle(tint)
            Text(label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 78)
        .phCard()
    }

    private func iconCircle(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 18, weight: .semibold))
            .foregroundStyle(Color.phInk)
            .frame(width: 44, height: 44)
            .background(Color.phSand, in: Circle())
            .accessibilityHidden(true)
    }

    private func menuRow(_ title: String, icon: String, count: Int?) -> some View {
        HStack(spacing: 12) {
            iconCircle(icon)
            Text(title).font(.headline).foregroundStyle(Color.phInk)
            Spacer()
            if let count { Text(count.formatted()).foregroundStyle(Color.phInk2) }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.phInk3)
        }
        .padding(PHSpacing.m)
        .contentShape(Rectangle())
    }

    private func statusPill(_ text: String, color: Color, background: Color) -> some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(background, in: RoundedRectangle(cornerRadius: PHRadius.s))
    }


    private var listingQueue: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                HStack {
                    Text("Oldest first").font(.subheadline.bold()).foregroundStyle(Color.phInk2)
                    Spacer()
                    Picker("Category", selection: $listingCategory) {
                        Text("All categories").tag("All categories")
                        ForEach(ActivityCategory.allCases) { Text($0.rawValue).tag($0.rawValue) }
                    }.pickerStyle(.menu)
                }
                if let error = loadErrors["Listings"] {
                    queueError(error)
                } else if listings.filter({ listingCategory == "All categories" || $0.category == listingCategory }).isEmpty {
                    ContentUnavailableView("No pending listings", systemImage: "checkmark.seal")
                }
                ForEach(listings.filter { listingCategory == "All categories" || $0.category == listingCategory }) { listing in
                    VStack(alignment: .leading, spacing: PHSpacing.s) {
                        HStack(alignment: .top) {
                            iconCircle("storefront")
                            VStack(alignment: .leading, spacing: 4) {
                                Text(listing.title).font(.headline)
                                Text(listing.providerName).font(.subheadline).foregroundStyle(Color.phInk2)
                                Text("\(listing.category) · \(listing.submittedAt.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption).foregroundStyle(Color.phInk2)
                            }
                            Spacer()
                            statusPill("Pending", color: .phWarning, background: .phWarningTint)
                        }
                        proofImage(listing.photoURLs.first ?? "")
                        Text(listing.description).font(.subheadline)
                        Label(listing.locationName, systemImage: "mappin.and.ellipse")
                            .font(.caption).foregroundStyle(Color.phInk2)
                        Text("\(listing.priceText) · Max \(listing.maxGroupSize) people")
                            .font(.caption).foregroundStyle(Color.phInk2)
                        if let id = listing.id {
                            HStack {
                                Button("Approve") {
                                    decision = AdminDecision(id: id, title: listing.title, kind: .listing, approved: true)
                                }.buttonStyle(.borderedProminent).tint(.phSuccess)
                                Button("Reject", role: .destructive) {
                                    decision = AdminDecision(id: id, title: listing.title, kind: .listing, approved: false)
                                }.buttonStyle(.bordered)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .phCard()
                }
            }
            .padding(PHSpacing.l)
        }
        .navigationTitle("Pending listings")
        .navigationBarTitleDisplayMode(.inline)
        .phScreenBackground()
        .refreshable { await refresh() }
    }


    private var eventQueue: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Picker("Event status", selection: $eventFilter) {
                    Text("Pending (\(pendingEvents.count))").tag("pending")
                    Text("Verified").tag("verified")
                    Text("Rejected").tag("rejected")
                }
                .pickerStyle(.segmented)
                if let error = loadErrors["Events"] {
                    queueError(error)
                } else if events.filter({ $0.status == eventFilter }).isEmpty {
                    ContentUnavailableView("No \(eventFilter) events", systemImage: "calendar")
                }
                ForEach(events.filter { $0.status == eventFilter }) { event in
                    VStack(alignment: .leading, spacing: PHSpacing.s) {
                        HStack(alignment: .top) {
                            iconCircle("calendar")
                            VStack(alignment: .leading, spacing: 4) {
                                Text(event.title).font(.headline)
                                Text("Host: \(event.organizerId)")
                                    .font(.caption).foregroundStyle(Color.phInk2)
                                if let date = event.createdAt {
                                    Text(date.formatted(date: .abbreviated, time: .shortened))
                                        .font(.caption).foregroundStyle(Color.phInk2)
                                }
                            }
                            Spacer()
                            statusPill(event.status.capitalized,
                                       color: event.status == "verified" ? .phSuccess : event.status == "rejected" ? .phBrand : .phWarning,
                                       background: event.status == "verified" ? .phSuccessTint : event.status == "rejected" ? .phBrandTint : .phWarningTint)
                        }
                        if let date = event.eventDate {
                            Label(date.formatted(date: .abbreviated, time: .shortened), systemImage: "calendar")
                                .font(.subheadline).foregroundStyle(Color.phInk2)
                        }
                        if !event.meetingPoint.isEmpty {
                            Label(event.meetingPoint, systemImage: "mappin.and.ellipse").font(.subheadline)
                        }
                        if let capacity = event.capacity {
                            Text("Capacity: \(capacity) · Price: Free").font(.caption).foregroundStyle(Color.phInk2)
                        }
                        if !event.details.isEmpty { Text(event.details).font(.subheadline) }
                        proofImage(event.proofURL)
                        if !event.note.isEmpty { Text("Reason: \(event.note)").font(.subheadline) }
                        if event.status == "pending" {
                            HStack {
                                Button("Verify") {
                                    decision = AdminDecision(id: event.id, title: event.title, kind: .event, approved: true)
                                }.buttonStyle(.borderedProminent).tint(.phSuccess)
                                Button("Reject", role: .destructive) {
                                    decision = AdminDecision(id: event.id, title: event.title, kind: .event, approved: false)
                                }.buttonStyle(.bordered)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .phCard()
                }
            }
            .padding(PHSpacing.l)
        }
        .navigationTitle("Community events")
        .navigationBarTitleDisplayMode(.inline)
        .phScreenBackground()
        .refreshable { await refresh() }
    }

    @ViewBuilder private func proofImage(_ source: String) -> some View {
        if !source.isEmpty, let url = URL(string: source) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .empty:
                    ProgressView().frame(maxWidth: .infinity, minHeight: 100)
                case .success(let image):
                    image.resizable().scaledToFit().frame(maxHeight: 180)
                        .frame(maxWidth: .infinity)
                case .failure:
                    Label("Image unavailable", systemImage: "photo")
                        .font(.caption).foregroundStyle(Color.phInk2)
                @unknown default:
                    EmptyView()
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: PHRadius.m))
        }
    }


    private var badgeCatalog: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Button {
                    badgeDraft = AdminBadgeDraft()
                } label: {
                    Label("Create badge", systemImage: "plus")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(8)
                }
                .buttonStyle(.borderedProminent)
                NavigationLink { AdminBadgeAwardsView() } label: {
                    menuRow("Award or revoke badges", icon: "medal", count: nil)
                        .phCard(padding: 0)
                }.buttonStyle(.plain)
                if let error = loadErrors["Badges"] {
                    queueError(error)
                } else if badges.isEmpty {
                    ContentUnavailableView("No badges yet", systemImage: "rosette", description: Text("Create a badge to add it to the catalog."))
                }
                ForEach(badges) { badge in
                    HStack(spacing: 12) {
                        iconCircle("rosette")
                        VStack(alignment: .leading, spacing: 4) {
                            Text(badge.name).font(.headline)
                            Text(badge.description).font(.subheadline).foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                        Button {
                            badgeDraft = AdminBadgeDraft(badgeID: badge.id, name: badge.name, description: badge.description)
                        } label: {
                            Image(systemName: "pencil")
                                .padding(8)
                        }
                        .accessibilityLabel("Edit \(badge.name)")
                    }
                    .phCard()
                }
            }
            .padding(PHSpacing.l)
        }
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
        .phScreenBackground()
        .refreshable { await refresh() }
    }


    private var auditHistory: some View {
        ScrollView {
            VStack(spacing: PHSpacing.m) {
                if let error = loadErrors["Audit log"] {
                    queueError(error)
                } else if logs.isEmpty {
                    ContentUnavailableView("No audit actions yet", systemImage: "doc.text.magnifyingglass")
                }
                ForEach(logs) { log in
                    HStack(alignment: .top, spacing: 14) {
                        VStack(alignment: .leading, spacing: 4) {
                            if let date = log.createdAt {
                                Text(date.formatted(.dateTime.day().month(.abbreviated)))
                                    .font(.caption).foregroundStyle(Color.phInk2)
                                Text(date.formatted(date: .omitted, time: .shortened)).font(.headline)
                            } else {
                                Text("Undated").font(.caption).foregroundStyle(Color.phInk2)
                            }
                        }
                        .frame(minWidth: 78, alignment: .leading)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(log.action.replacingOccurrences(of: "_", with: " ").capitalized)
                                .font(.headline)
                            if !log.notes.isEmpty { Text(log.notes).font(.subheadline) }
                            Text("Admin: \(log.actorID)")
                                .font(.caption).foregroundStyle(Color.phInk2)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .phCard()
                }
            }
            .padding(PHSpacing.l)
        }
        .navigationTitle("Audit log")
        .navigationBarTitleDisplayMode(.inline)
        .phScreenBackground()
        .refreshable { await refresh() }
    }

    private func queueError(_ error: String) -> some View {
        Label(error, systemImage: "exclamationmark.triangle")
            .font(.caption).foregroundStyle(Color.phBrand)
            .frame(maxWidth: .infinity, alignment: .leading)
            .phCard()
    }


    private func refresh() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        let db = Firestore.firestore()

        do {
            let snapshot = try await db.collection(FirestoreCollections.users).getDocuments()
            userCount = snapshot.documents.filter {
                ($0.data()["accountStatus"] as? String ?? "active") == "active"
            }.count
            suspendedCount = snapshot.documents.filter { $0.data()["accountStatus"] as? String == "suspended" }.count
            loadErrors["Users"] = nil
            loadedSections.insert("Users")
        } catch { loadErrors["Users"] = error.localizedDescription }

        do {
            let snapshot = try await db.collection(FirestoreCollections.reports)
                .whereField("status", isEqualTo: "open").getDocuments()
            openListingReports = snapshot.documents.filter { $0.data()["targetType"] as? String == "listing" }.count
            if let actor = ReviewActor(user: session.currentUser) {
                await reviewsStore.loadReportedReviews(actor: actor)
                loadErrors["Reports"] = reviewsStore.storageError
            }
            if loadErrors["Reports"] == nil { loadedSections.insert("Reports") }
        } catch { loadErrors["Reports"] = error.localizedDescription }

        do {
            let snapshot = try await db.collection(FirestoreCollections.listings)
                .whereField("status", isEqualTo: ListingStatus.pending.rawValue)
                .getDocuments()
            listings = try snapshot.documents.map { try $0.data(as: Listing.self) }
                .sorted { $0.submittedAt < $1.submittedAt }
            loadErrors["Listings"] = nil
            loadedSections.insert("Listings")
        } catch { loadErrors["Listings"] = error.localizedDescription }

        do {
            let snapshot = try await db.collection(FirestoreCollections.events).getDocuments()
            events = snapshot.documents.map { doc in
                let data = doc.data()
                return AdminEventRow(id: doc.documentID,
                                     title: data["title"] as? String ?? "Untitled event",
                                     organizerId: data["organizerId"] as? String ?? "Unknown host",
                                     status: data["verificationStatus"] as? String ?? "pending",
                                     proofURL: data["proofImageURL"] as? String ?? "",
                                     note: data["adminNote"] as? String ?? "",
                                     eventDate: (data["eventDate"] as? Timestamp)?.dateValue(),
                                     meetingPoint: data["meetingPoint"] as? String ?? "",
                                     capacity: data["capacity"] as? Int,
                                     details: data["description"] as? String ?? "",
                                     createdAt: (data["createdAt"] as? Timestamp)?.dateValue())
            }.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            loadErrors["Events"] = nil
            loadedSections.insert("Events")
        } catch { loadErrors["Events"] = error.localizedDescription }

        do {
            let snapshot = try await db.collection(FirestoreCollections.badges).getDocuments()
            badges = snapshot.documents.map { doc in
                let data = doc.data()
                return SimpleBadge(id: doc.documentID,
                                   name: data["name"] as? String ?? "Unnamed badge",
                                   description: data["description"] as? String ?? "",
                                   iconURL: data["iconURL"] as? String ?? "")
            }.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            loadErrors["Badges"] = nil
            loadedSections.insert("Badges")
        } catch { loadErrors["Badges"] = error.localizedDescription }

        do {
            let snapshot = try await db.collection(FirestoreCollections.auditLogs).getDocuments()
            logs = snapshot.documents.map { doc in
                let data = doc.data()
                return AdminLogRow(id: doc.documentID,
                                   action: data["action"] as? String ?? "Action",
                                   actorID: data["actorId"] as? String ?? "Unknown",
                                   notes: data["notes"] as? String ?? "",
                                   createdAt: (data["createdAt"] as? Timestamp)?.dateValue())
            }.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            loadErrors["Audit log"] = nil
            loadedSections.insert("Audit log")
        } catch { loadErrors["Audit log"] = error.localizedDescription }
    }

    private func requireAdmin() throws -> String {
        guard let user = session.currentUser, user.role == .admin, let id = user.id else {
            throw NSError(domain: "Admin", code: 1, userInfo: [NSLocalizedDescriptionKey: "Sign in as an admin to perform this action."])
        }
        return id
    }

    private func auditData(adminID: String, action: String, targetID: String, notes: String) -> [String: Any] {
        ["actorId": adminID, "action": action, "targetId": targetID,
         "notes": notes, "createdAt": FieldValue.serverTimestamp()]
    }

    private func applyDecision(_ item: AdminDecision, reason: String) async throws {
        let adminID = try requireAdmin()
        let db = Firestore.firestore()
        let batch = db.batch()
        let collection = item.kind == .listing ? FirestoreCollections.listings : FirestoreCollections.events
        let status = item.approved ? (item.kind == .listing ? "approved" : "verified") : "rejected"
        let field = item.kind == .listing ? "status" : "verificationStatus"
        let target = db.collection(collection).document(item.id)
        batch.updateData([field: status, "adminNote": reason, "reviewedAt": FieldValue.serverTimestamp()], forDocument: target)
        let action = "\(item.kind == .listing ? "LISTING" : "EVENT")_\(status.uppercased())"
        let notes = "\(item.title) — \(status)" + (reason.isEmpty ? "" : ". Reason: \(reason)")
        batch.setData(auditData(adminID: adminID, action: action, targetID: item.id, notes: notes),
                      forDocument: db.collection(FirestoreCollections.auditLogs).document())
        try await batch.commit()
        await refresh()
    }

    private func saveBadge(_ draft: AdminBadgeDraft, name: String, description: String) async throws {
        let adminID = try requireAdmin()
        let db = Firestore.firestore()
        let collection = db.collection(FirestoreCollections.badges)
        let ref = draft.badgeID.map { collection.document($0) } ?? collection.document()
        let batch = db.batch()
        if draft.badgeID == nil {
            batch.setData(["id": ref.documentID, "name": name, "description": description,
                           "iconURL": "", "createdAt": FieldValue.serverTimestamp()], forDocument: ref)
        } else {
            batch.updateData(["name": name, "description": description], forDocument: ref)
        }
        let action = draft.badgeID == nil ? "BADGE_CREATED" : "BADGE_UPDATED"
        batch.setData(auditData(adminID: adminID, action: action, targetID: ref.documentID, notes: name),
                      forDocument: db.collection(FirestoreCollections.auditLogs).document())
        try await batch.commit()
        await refresh()
    }
}

private struct AdminEventRow: Identifiable {
    let id: String
    let title: String
    let organizerId: String
    let status: String
    let proofURL: String
    let note: String
    let eventDate: Date?
    let meetingPoint: String
    let capacity: Int?
    let details: String
    let createdAt: Date?
}

private struct AdminLogRow: Identifiable {
    let id: String
    let action: String
    let actorID: String
    let notes: String
    let createdAt: Date?
}

private struct AdminDecision: Identifiable {
    enum Kind { case listing, event }
    let id: String
    let title: String
    let kind: Kind
    let approved: Bool

    var verb: String { approved ? (kind == .listing ? "Approve" : "Verify") : "Reject" }
}

private struct AdminDecisionSheet: View {
    @Environment(\.dismiss) private var dismiss
    let decision: AdminDecision
    let onSave: (String) async throws -> Void
    @State private var reason = ""
    @State private var saving = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section { Text(decision.title).font(.headline) }
                Section(decision.approved ? "Note (optional)" : "Rejection reason (required)") {
                    TextField("Enter reason", text: $reason, axis: .vertical).lineLimit(3...6)
                }
                if let error { Text(error).foregroundStyle(Color.phBrand) }
                Button(decision.verb, role: decision.approved ? nil : .destructive) {
                    Task {
                        saving = true
                        defer { saving = false }
                        do { try await onSave(reason.trimmingCharacters(in: .whitespacesAndNewlines)); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }
                }
                .disabled(saving || (!decision.approved && reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            }
            .navigationTitle("\(decision.verb) submission")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) } }
            .interactiveDismissDisabled(saving)
        }
        .tint(.phBrand)
    }
}

private struct AdminBadgeDraft: Identifiable {
    var id = UUID()
    var badgeID: String? = nil
    var name = ""
    var description = ""
}

private struct AdminBadgeEditor: View {
    @Environment(\.dismiss) private var dismiss
    let draft: AdminBadgeDraft
    let onSave: (String, String) async throws -> Void
    @State private var name: String
    @State private var description: String
    @State private var saving = false
    @State private var error: String?

    init(draft: AdminBadgeDraft, onSave: @escaping (String, String) async throws -> Void) {
        self.draft = draft
        self.onSave = onSave
        _name = State(initialValue: draft.name)
        _description = State(initialValue: draft.description)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Badge details") {
                    TextField("Badge name", text: $name)
                    TextField("Description", text: $description, axis: .vertical).lineLimit(3...6)
                }
                if let error { Text(error).foregroundStyle(Color.phBrand) }
                Button(saving ? "Saving…" : "Save badge") {
                    Task {
                        saving = true
                        defer { saving = false }
                        do {
                            try await onSave(name.trimmingCharacters(in: .whitespacesAndNewlines), description.trimmingCharacters(in: .whitespacesAndNewlines))
                            dismiss()
                        } catch { self.error = error.localizedDescription }
                    }
                }
                .disabled(saving || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .navigationTitle(draft.badgeID == nil ? "Create badge" : "Edit badge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) } }
            .interactiveDismissDisabled(saving)
        }
        .tint(.phBrand)
    }
}

#Preview {
    AdminHomeView().environment(SessionStore()).environment(ReviewsStore())
}
