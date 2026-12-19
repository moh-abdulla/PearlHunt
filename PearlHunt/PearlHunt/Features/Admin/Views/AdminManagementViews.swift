import SwiftUI
import FirebaseFirestore

private enum AdminAccess {
    static func uid(_ session: SessionStore) throws -> String {
        guard let user = session.currentUser, user.role == .admin, let uid = user.id else {
            throw NSError(domain: "Admin", code: 1, userInfo: [NSLocalizedDescriptionKey: "An admin account is required."])
        }
        return uid
    }

    static func audit(_ batch: WriteBatch, db: Firestore, adminID: String, action: String, target: String, notes: String) {
        batch.setData(["actorId": adminID, "action": action, "targetId": target,
                       "notes": notes, "createdAt": FieldValue.serverTimestamp()],
                      forDocument: db.collection(FirestoreCollections.auditLogs).document())
    }
}

private struct AdminUserRow: Identifiable {
    let id: String
    let name: String
    let email: String
    let role: String
    let status: String
    let joined: Date?

    init(_ doc: QueryDocumentSnapshot) {
        let data = doc.data()
        id = doc.documentID
        name = data["fullName"] as? String ?? "Unnamed user"
        email = data["email"] as? String ?? ""
        role = data["role"] as? String ?? "explorer"
        status = data["accountStatus"] as? String ?? "active"
        joined = (data["createdAt"] as? Timestamp)?.dateValue()
    }

    var initials: String { name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init).joined().uppercased() }
}

private func adminBadge(_ doc: QueryDocumentSnapshot) -> SimpleBadge {
    let data = doc.data()
    return SimpleBadge(id: doc.documentID, name: data["name"] as? String ?? "Unnamed badge",
                       description: data["description"] as? String ?? "", iconURL: data["iconURL"] as? String ?? "")
}

private struct AdminErrorText: View {
    let message: String
    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.footnote).foregroundStyle(Color.phBrand)
            .frame(maxWidth: .infinity, alignment: .leading)
            .phCard()
    }
}


struct AdminUserDirectoryView: View {
    var approvalsOnly = false
    var embedded = false
    @Environment(SessionStore.self) private var session
    @State private var users: [AdminUserRow] = []
    @State private var search = ""
    @State private var error: String?
    @State private var loading = false
    @State private var selected: AccountDecision?

    private var filtered: [AdminUserRow] {
        users.filter { user in
            (!approvalsOnly || user.status == "pending") &&
            (search.isEmpty || user.name.localizedCaseInsensitiveContains(search) || user.email.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        if embedded { content } else { NavigationStack { content } }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                if let error { AdminErrorText(message: error) }
                if approvalsOnly {
                    Text("Only accounts with a pending approval record appear here.")
                        .font(.footnote).foregroundStyle(Color.phInk2)
                }
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Color.phInk2)
                    TextField("Search by name or email", text: $search)
                }.phCard()
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if filtered.isEmpty && !loading && error == nil {
                    ContentUnavailableView(approvalsOnly ? "No pending accounts" : "No users found", systemImage: "person.crop.circle.badge.questionmark")
                }
                ForEach(filtered) { user in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(user.initials).font(.headline).foregroundStyle(Color.phBrand)
                                .frame(width: 44, height: 44).background(Color.phBrandTint, in: Circle())
                            VStack(alignment: .leading, spacing: 4) {
                                Text(user.name).font(.headline)
                                Text(user.email).font(.caption).foregroundStyle(Color.phInk2)
                                Text(UserRole(rawValue: user.role)?.displayName ?? user.role.capitalized)
                                    .font(.caption).foregroundStyle(Color.phInk2)
                                if let joined = user.joined {
                                    Text("Joined \(joined.formatted(date: .abbreviated, time: .omitted))")
                                        .font(.caption2).foregroundStyle(Color.phInk3)
                                }
                            }
                            Spacer()
                            Text(user.status.capitalized).font(.caption.bold())
                                .foregroundStyle(user.status == "active" ? Color.phSuccess : Color.phBrand)
                                .padding(7).background(user.status == "active" ? Color.phSuccessTint : Color.phBrandTint, in: RoundedRectangle(cornerRadius: 8))
                        }
                        if user.id != session.currentUser?.id && user.role != "admin" {
                            HStack {
                                if user.status == "pending" {
                                    Button("Approve") { selected = AccountDecision(user: user, status: "active") }.buttonStyle(.borderedProminent).tint(.phSuccess)
                                    Button("Reject", role: .destructive) { selected = AccountDecision(user: user, status: "rejected") }.buttonStyle(.bordered)
                                } else if user.status == "active" {
                                    Button("Mark suspended", role: .destructive) { selected = AccountDecision(user: user, status: "suspended") }.buttonStyle(.bordered)
                                } else {
                                    Button("Mark active") { selected = AccountDecision(user: user, status: "active") }.buttonStyle(.bordered)
                                }
                            }
                        }
                    }.phCard()
                }
                Text("Account decisions update the profile status record. Login and access enforcement must be connected by the authentication team.")
                    .font(.footnote).foregroundStyle(Color.phInk2)
            }.padding(PHSpacing.l)
        }
        .navigationTitle(approvalsOnly ? "Account approvals" : "Users")
        .phScreenBackground()
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $selected) { item in
            AdminReasonSheet(title: "Mark \(item.user.name) as \(item.status)", action: "Save decision", needsReason: true) { reason in
                try await update(item, reason: reason)
            }
        }
    }

    private func load() async {
        loading = true; defer { loading = false }
        do {
            _ = try AdminAccess.uid(session)
            let snapshot = try await Firestore.firestore().collection(FirestoreCollections.users).getDocuments()
            users = snapshot.documents.map(AdminUserRow.init).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    private func update(_ item: AccountDecision, reason: String) async throws {
        let uid = try AdminAccess.uid(session)
        guard item.user.id != uid, item.user.role != "admin" else { return }
        let db = Firestore.firestore()
        let batch = db.batch()
        batch.updateData(["accountStatus": item.status, "accountStatusReason": reason, "accountReviewedAt": FieldValue.serverTimestamp()],
                         forDocument: db.collection(FirestoreCollections.users).document(item.user.id))
        AdminAccess.audit(batch, db: db, adminID: uid, action: "ACCOUNT_\(item.status.uppercased())", target: item.user.id,
                          notes: "\(item.user.name): \(reason)")
        try await batch.commit()
        await load()
    }
}

private struct AccountDecision: Identifiable {
    let user: AdminUserRow
    let status: String
    var id: String { user.id + status }
}


struct AdminReportsHomeView: View {
    @State private var section = 0
    var body: some View {
        VStack(spacing: 0) {
            Picker("Report type", selection: $section) {
                Text("Reviews").tag(0)
                Text("Listings").tag(1)
            }.pickerStyle(.segmented).padding(.horizontal, PHSpacing.l).padding(.top, 8)
            if section == 0 { ReviewReportsAdminView() } else { AdminListingReportsView() }
        }.phScreenBackground()
    }
}

private struct AdminReportGroup: Identifiable {
    let id: String
    let title: String
    let reportIDs: [String]
    let reasons: [String]
}

private struct ListingReportDecision: Identifiable {
    let report: AdminReportGroup
    let archive: Bool
    var id: String { report.id + String(archive) }
}

struct AdminListingReportsView: View {
    @Environment(SessionStore.self) private var session
    @State private var groups: [AdminReportGroup] = []
    @State private var error: String?
    @State private var loading = false
    @State private var selected: ListingReportDecision?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PHSpacing.m) {
                    if let error { AdminErrorText(message: error) }
                    if loading { ProgressView().frame(maxWidth: .infinity) }
                    if groups.isEmpty && !loading && error == nil {
                        ContentUnavailableView("No open listing reports", systemImage: "flag.slash")
                    }
                    ForEach(groups) { group in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(group.title).font(.headline)
                                Spacer()
                                Text("\(group.reportIDs.count) reports").font(.caption.bold()).foregroundStyle(Color.phBrand)
                            }
                            ForEach(Array(group.reasons.enumerated()), id: \.offset) { _, reason in
                                Text("Reason: \(reason)").font(.subheadline).foregroundStyle(Color.phInk2)
                            }
                            HStack {
                                Button("Dismiss reports") { selected = ListingReportDecision(report: group, archive: false) }.buttonStyle(.bordered)
                                Button("Archive listing", role: .destructive) { selected = ListingReportDecision(report: group, archive: true) }.buttonStyle(.bordered)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).phCard()
                    }
                }.padding(PHSpacing.l)
            }.navigationTitle("Listing reports").phScreenBackground()
                .task { await load() }.refreshable { await load() }
        }
        .sheet(item: $selected) { item in
            AdminReasonSheet(title: item.archive ? "Archive listing" : "Dismiss reports", action: "Confirm", needsReason: true) { reason in
                try await decide(item, reason: reason)
            }
        }
    }

    private func load() async {
        loading = true; defer { loading = false }
        do {
            _ = try AdminAccess.uid(session)
            let db = Firestore.firestore()
            let snapshot = try await db.collection(FirestoreCollections.reports).whereField("status", isEqualTo: "open").getDocuments()
            let items = snapshot.documents.filter { $0.data()["targetType"] as? String == "listing" && $0.data()["targetId"] is String }
            let grouped = Dictionary(grouping: items) { $0.data()["targetId"] as? String ?? "" }
            var result: [AdminReportGroup] = []
            for (id, docs) in grouped where !id.isEmpty {
                let listing = try await db.collection(FirestoreCollections.listings).document(id).getDocument()
                result.append(AdminReportGroup(id: id, title: listing.data()?["title"] as? String ?? "Unavailable listing",
                                               reportIDs: docs.map(\.documentID), reasons: docs.map { $0.data()["reason"] as? String ?? "No reason supplied" }))
            }
            groups = result.sorted { $0.reportIDs.count > $1.reportIDs.count }
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    private func decide(_ item: ListingReportDecision, reason: String) async throws {
        let uid = try AdminAccess.uid(session)
        let db = Firestore.firestore()
        let batch = db.batch()
        if item.archive {
            batch.updateData(["status": ListingStatus.archived.rawValue, "adminNote": reason, "reviewedAt": FieldValue.serverTimestamp()],
                             forDocument: db.collection(FirestoreCollections.listings).document(item.report.id))
        }
        for id in item.report.reportIDs {
            batch.updateData(["status": item.archive ? "resolved" : "dismissed", "adminNote": reason,
                              "reviewedAt": FieldValue.serverTimestamp(), "reviewedBy": uid],
                             forDocument: db.collection(FirestoreCollections.reports).document(id))
        }
        AdminAccess.audit(batch, db: db, adminID: uid, action: item.archive ? "LISTING_ARCHIVED" : "LISTING_REPORTS_DISMISSED",
                          target: item.report.id, notes: "\(item.report.title): \(reason)")
        try await batch.commit()
        await load()
    }
}


struct AdminBadgeAwardsView: View {
    @Environment(SessionStore.self) private var session
    @State private var users: [AdminUserRow] = []
    @State private var badges: [SimpleBadge] = []
    @State private var userID = ""
    @State private var assignments: [SimpleUserBadge] = []
    @State private var error: String?
    @State private var loading = false
    @State private var saving = false
    @State private var loadedUserID: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                if let error { AdminErrorText(message: error) }
                Picker("Recipient", selection: $userID) {
                    Text("Select user").tag("")
                    ForEach(users) { user in Text("\(user.name) · \(user.email)").tag(user.id) }
                }.frame(maxWidth: .infinity, alignment: .leading).phCard()
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if badges.isEmpty && !loading { Text("Create a badge in the catalog first.").foregroundStyle(Color.phInk2) }
                ForEach(badges) { badge in
                    let awarded = assignments.contains { $0.badgeId == badge.id && $0.isActive }
                    HStack {
                        Image(systemName: "rosette").font(.title2).foregroundStyle(Color.phWarning)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(badge.name).font(.headline)
                            Text(badge.description).font(.caption).foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                        Button(awarded ? "Revoke" : "Award", role: awarded ? .destructive : nil) {
                            Task { await change(badge, active: !awarded) }
                        }.buttonStyle(.borderedProminent).tint(awarded ? .phBrand : .phSuccess)
                            .disabled(userID.isEmpty || loadedUserID != userID || loading || saving)
                    }.phCard()
                }
            }.padding(PHSpacing.l)
        }
        .navigationTitle("Badge awards").navigationBarTitleDisplayMode(.inline)
        .phScreenBackground()
        .task { await loadCatalog() }
        .task(id: userID) { await loadAssignments(for: userID) }
        .refreshable { await loadCatalog(); await loadAssignments(for: userID) }
    }

    private func loadCatalog() async {
        do {
            _ = try AdminAccess.uid(session)
            let db = Firestore.firestore()
            let userSnapshot = try await db.collection(FirestoreCollections.users).getDocuments()
            users = userSnapshot.documents.map(AdminUserRow.init).sorted { $0.name < $1.name }
            let badgeSnapshot = try await db.collection(FirestoreCollections.badges).getDocuments()
            badges = badgeSnapshot.documents.map(adminBadge).sorted { $0.name < $1.name }
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    private func loadAssignments(for selectedUser: String) async {
        loadedUserID = nil
        assignments = []
        guard !selectedUser.isEmpty else { return }
        loading = true; defer { loading = false }
        do {
            let snapshot = try await Firestore.firestore().collection(FirestoreCollections.userBadges)
                .whereField("userId", isEqualTo: selectedUser).getDocuments()
            guard userID == selectedUser, !Task.isCancelled else { return }
            assignments = snapshot.documents.map { doc in
                let data = doc.data()
                return SimpleUserBadge(id: doc.documentID, userId: selectedUser,
                                       badgeId: data["badgeId"] as? String ?? "", isActive: data["isActive"] as? Bool ?? false)
            }
            loadedUserID = selectedUser
            error = nil
        } catch { self.error = error.localizedDescription }
    }

    private func change(_ badge: SimpleBadge, active: Bool) async {
        guard !saving, loadedUserID == userID, !userID.isEmpty else { return }
        let selectedUser = userID
        saving = true; defer { saving = false }
        do {
            let uid = try AdminAccess.uid(session)
            let db = Firestore.firestore()
            let collection = db.collection(FirestoreCollections.userBadges)
            let matching = assignments.filter { $0.badgeId == badge.id }
            let batch = db.batch()
            if matching.isEmpty && active {
                let document = collection.document("\(selectedUser)_\(badge.id)")
                batch.setData(["id": document.documentID, "userId": selectedUser, "badgeId": badge.id,
                               "isActive": true, "awardedBy": uid, "awardedAt": FieldValue.serverTimestamp()], forDocument: document, merge: true)
            } else {
                for item in matching {
                    batch.updateData(["isActive": active, "updatedAt": FieldValue.serverTimestamp(), "updatedBy": uid],
                                     forDocument: collection.document(item.id))
                }
            }
            AdminAccess.audit(batch, db: db, adminID: uid, action: active ? "BADGE_AWARDED" : "BADGE_REVOKED",
                              target: selectedUser, notes: badge.name)
            try await batch.commit()
            await loadAssignments(for: userID)
        } catch { self.error = error.localizedDescription }
    }
}

struct MyBadgesView: View {
    @Environment(SessionStore.self) private var session
    @State private var badges: [SimpleBadge] = []
    @State private var error: String?
    @State private var loading = false

    var body: some View {
        ScrollView {
            VStack(spacing: PHSpacing.m) {
                if loading { ProgressView().frame(maxWidth: .infinity) }
                if let error { AdminErrorText(message: error) }
                if badges.isEmpty && !loading && error == nil { ContentUnavailableView("No earned badges yet", systemImage: "rosette") }
                ForEach(badges) { badge in
                    HStack(spacing: 14) {
                        Image(systemName: "rosette").font(.largeTitle).foregroundStyle(Color.phWarning)
                        VStack(alignment: .leading) {
                            Text(badge.name).font(.headline)
                            Text(badge.description).font(.subheadline).foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                    }.phCard()
                }
            }.padding(PHSpacing.l)
        }.navigationTitle("My badges").phScreenBackground()
            .task(id: session.currentUser?.id) { await load() }.refreshable { await load() }
    }

    private func load() async {
        badges = []; error = nil
        guard let uid = session.currentUser?.id else { return }
        loading = true; defer { loading = false }
        do {
            let db = Firestore.firestore()
            let snapshot = try await db.collection(FirestoreCollections.userBadges).whereField("userId", isEqualTo: uid).getDocuments()
            let ids = Set(snapshot.documents.compactMap { doc -> String? in
                let data = doc.data()
                return data["isActive"] as? Bool == true ? data["badgeId"] as? String : nil
            })
            var result: [SimpleBadge] = []
            for id in ids {
                let doc = try await db.collection(FirestoreCollections.badges).document(id).getDocument()
                if let data = doc.data() {
                    result.append(SimpleBadge(id: id, name: data["name"] as? String ?? "Unnamed badge",
                                              description: data["description"] as? String ?? "", iconURL: data["iconURL"] as? String ?? ""))
                }
            }
            guard session.currentUser?.id == uid else { return }
            badges = result.sorted { $0.name < $1.name }
        } catch { self.error = error.localizedDescription }
    }
}

struct AdminCategoriesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.s) {
                ForEach(ActivityCategory.allCases) { category in
                    HStack(spacing: 12) {
                        Image(systemName: category.symbol).foregroundStyle(Color(hex: category.palette.ink))
                            .frame(width: 42, height: 42).background(Color(hex: category.palette.top), in: RoundedRectangle(cornerRadius: 10))
                        Text(category.rawValue).font(.headline)
                        Spacer()
                    }.phCard()
                }
                Text("These categories come from the shared ActivityCategory model. Editing categories requires the listing and discovery teams to adopt a shared editable catalog.")
                    .font(.footnote).foregroundStyle(Color.phInk2)
            }.padding(PHSpacing.l)
        }.navigationTitle("Categories").phScreenBackground()
    }
}

private struct AdminReasonSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let action: String
    let needsReason: Bool
    let save: (String) async throws -> Void
    @State private var reason = ""
    @State private var error: String?
    @State private var saving = false
    var body: some View {
        NavigationStack {
            Form {
                Section("Decision reason") { TextField("Enter reason", text: $reason, axis: .vertical).lineLimit(3...6) }
                if let error { Text(error).foregroundStyle(Color.phBrand) }
                Button(saving ? "Saving…" : action) {
                    Task {
                        saving = true; defer { saving = false }
                        do { try await save(reason.trimmingCharacters(in: .whitespacesAndNewlines)); dismiss() }
                        catch { self.error = error.localizedDescription }
                    }
                }.disabled(saving || (needsReason && reason.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
            }.navigationTitle(title).navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(saving) } }
                .interactiveDismissDisabled(saving)
        }.tint(.phBrand)
    }
}
