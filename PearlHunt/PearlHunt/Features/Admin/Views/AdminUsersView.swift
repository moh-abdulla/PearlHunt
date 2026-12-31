import SwiftUI
import FirebaseFirestore

// F9 · Admin — Users tab: search everyone, open a person, warn, suspend or reinstate them.
// A suspended account is stopped at sign-in by AppRouter (SuspendedAccountView) until the
// suspension ends or an admin reinstates it.

struct AdminUserRow: Identifiable, Hashable {
    let id: String
    let name: String
    let email: String
    let username: String
    let role: UserRole
    let photoURL: String?
    let joined: Date?
    let accountStatus: String
    let suspendedUntil: Date?
    let suspensionReason: String
    let warningCount: Int
    let providerStatus: String
    let businessName: String
    let crNumber: String
    let documentURL: String

    init(id: String, data: [String: Any]) {
        self.id = id
        name = data.adminString("fullName").isEmpty ? "PearlHunt member" : data.adminString("fullName")
        email = data.adminString("email")
        username = data.adminString("username")
        role = UserRole(rawValue: data.adminString("role")) ?? .explorer
        let photo = data.adminString("photoURL")
        photoURL = photo.isEmpty ? nil : photo
        joined = data.adminDate("createdAt")
        accountStatus = data.adminString("accountStatus")
        suspendedUntil = data.adminDate("suspendedUntil")
        suspensionReason = data.adminString("suspensionReason")
        warningCount = data.adminInt("warningCount") ?? 0
        providerStatus = data.adminString("providerStatus")
        businessName = data.adminString("businessName")
        crNumber = data.adminString("crNumber")
        documentURL = data.adminString("documentURL")
    }

    /// Suspended right now (a timed suspension that has ended counts as active again).
    var isSuspended: Bool {
        accountStatus == "suspended" && (suspendedUntil.map { $0 > .now } ?? true)
    }

    var statusText: String {
        if isSuspended { return "Suspended" }
        if role == .provider && providerStatus == "pending" { return "Pending" }
        if role == .provider && providerStatus == "rejected" { return "Rejected" }
        return "Active"
    }

    var statusTone: AdminPill.Tone {
        switch statusText {
        case "Suspended", "Rejected": .brand
        case "Pending": .warning
        default: .success
        }
    }
}

struct AdminUsersView: View {
    @State private var users: [AdminUserRow] = []
    @State private var search = ""
    @State private var filter = "All"
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?

    private let filters = ["All", "Explorers", "Providers", "Hosts", "Suspended"]

    private var shown: [AdminUserRow] {
        users.filter { user in
            let matchesFilter: Bool = switch filter {
            case "Explorers": user.role == .explorer
            case "Providers": user.role == .provider
            case "Hosts": user.role == .host
            case "Suspended": user.isSuspended
            default: true
            }
            let query = search.trimmingCharacters(in: .whitespaces)
            let matchesSearch = query.isEmpty
                || user.name.localizedCaseInsensitiveContains(query)
                || user.email.localizedCaseInsensitiveContains(query)
                || user.username.localizedCaseInsensitiveContains(query)
            return matchesFilter && matchesSearch
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filters, id: \.self) { item in
                                Button(item) { filter = item }
                                    .font(.phSubhead.weight(.semibold))
                                    .foregroundStyle(filter == item ? Color.white : Color.phInk)
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 36)
                                    .background(filter == item ? Color.phInk : Color.phSurface, in: Capsule())
                                    .overlay(Capsule().stroke(Color.phLine, lineWidth: filter == item ? 0 : 1))
                                    .accessibilityAddTraits(filter == item ? .isSelected : [])
                            }
                        }
                    }

                    if let errorMessage {
                        AdminLoadError(message: errorMessage) { Task { await load() } }
                    } else if isLoading && !loaded {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                    } else if shown.isEmpty {
                        ContentUnavailableView.search(text: search)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { index, user in
                                if index > 0 { Divider().overlay(Color.phLine) }
                                NavigationLink {
                                    AdminUserDetailView(userId: user.id, initial: user) { updated in
                                        if let i = users.firstIndex(where: { $0.id == updated.id }) { users[i] = updated }
                                    }
                                } label: {
                                    row(user)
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
            .navigationTitle("Users")
            .searchable(text: $search, prompt: "Search by name, username or email")
            .task { if !loaded { await load() } }
            .refreshable { await load() }
        }
        .tint(.phBrand)
    }

    private func row(_ user: AdminUserRow) -> some View {
        HStack(spacing: 12) {
            ChatAvatar(name: user.name, seed: user.id, photoURL: user.photoURL, size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(user.name).font(.phHeadline).foregroundStyle(Color.phInk)
                Text(subtitle(user)).font(.phFootnote).foregroundStyle(Color.phInk2)
            }
            Spacer()
            if user.role == .admin {
                AdminPill(text: "Admin", tone: .neutral)
            } else {
                AdminPill(text: user.statusText, tone: user.statusTone)
            }
        }
        .padding(PHSpacing.m)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func subtitle(_ user: AdminUserRow) -> String {
        var parts = [user.role.displayName]
        if user.warningCount > 0 {
            parts.append("\(user.warningCount) warning\(user.warningCount == 1 ? "" : "s")")
        } else if let joined = user.joined {
            parts.append("joined \(joined.formatted(.dateTime.month(.abbreviated).year()))")
        }
        return parts.joined(separator: " · ")
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let snapshot = try await AdminService.db.collection(FirestoreCollections.users).getDocuments()
            users = snapshot.documents
                .map { AdminUserRow(id: $0.documentID, data: $0.data()) }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load users. \(error.localizedDescription)"
        }
    }
}

// MARK: - One person

struct AdminUserDetailView: View {
    @Environment(SessionStore.self) private var session
    let userId: String
    @State var initial: AdminUserRow?
    var onChange: (AdminUserRow) -> Void = { _ in }

    @State private var bookingCount: Int?
    @State private var reportCount: Int?
    @State private var reports: [AdminReportItem] = []
    @State private var showSuspend = false
    @State private var showWarning = false
    @State private var showReinstate = false
    @State private var showDocument = false
    @State private var errorMessage: String?

    private var user: AdminUserRow? { initial }
    private var isMe: Bool { userId == session.currentUser?.id }

    var body: some View {
        ScrollView {
            if let user {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    header(user)
                    stats(user)

                    if user.isSuspended {
                        VStack(alignment: .leading, spacing: 6) {
                            Label(user.suspendedUntil.map { "Suspended until \($0.formatted(date: .abbreviated, time: .shortened))" }
                                  ?? "Suspended permanently", systemImage: "hand.raised.fill")
                                .font(.phHeadline).foregroundStyle(Color.phBrand)
                            if !user.suspensionReason.isEmpty {
                                Text("Reason: \(user.suspensionReason)").font(.phSubhead).foregroundStyle(Color.phInk2)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(PHSpacing.m)
                        .background(Color.phBrandTint, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                    }

                    if user.role == .provider {
                        // F5 sign-up details: the admin can always re-check a provider's business.
                        Text("Business").font(.phTitle2).foregroundStyle(Color.phInk)
                        VStack(spacing: 0) {
                            AdminDetailRow(label: "Business name", value: user.businessName)
                            Divider().overlay(Color.phLine)
                            AdminDetailRow(label: "CR number", value: user.crNumber)
                            Divider().overlay(Color.phLine)
                            if user.documentURL.isEmpty {
                                AdminDetailRow(label: "Document", value: "Not uploaded")
                            } else {
                                Button { showDocument = true } label: {
                                    AdminMenuRow(title: "Commercial registration", systemImage: "doc.text")
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .phCard(padding: 0)
                    }

                    Text("Recent reports").font(.phTitle2).foregroundStyle(Color.phInk)
                    if reports.isEmpty {
                        Text(reportCount == nil ? "Loading…" : "No one has reported \(firstName(user)).")
                            .font(.phSubhead).foregroundStyle(Color.phInk2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .phCard()
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(reports.prefix(5).enumerated()), id: \.element.id) { index, report in
                                if index > 0 { Divider().overlay(Color.phLine) }
                                HStack(spacing: 12) {
                                    AdminIcon(systemImage: "flag", tint: report.status == "open" ? .phBrand : .phInk2)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(report.reason).font(.phHeadline).foregroundStyle(Color.phInk)
                                        Text("\(report.kind.label) · \(report.createdAt?.formatted(.dateTime.day().month(.abbreviated)) ?? "") · \(report.status)")
                                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                                    }
                                    Spacer()
                                }
                                .padding(PHSpacing.m)
                            }
                        }
                        .phCard(padding: 0)
                    }

                    if let errorMessage {
                        Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                    }

                    if !isMe {
                        // F6: message this person directly (e.g. to explain a warning).
                        MessagePersonButton(userId: user.id, name: user.name, photoURL: user.photoURL,
                                            title: "Message \(firstName(user))")
                            .font(.phSubhead.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .phCard(padding: 0)
                    }

                    if !isMe && user.role != .admin {
                        VStack(spacing: 10) {
                            if user.isSuspended {
                                PHButton("Reinstate account", kind: .dark) { showReinstate = true }
                            } else {
                                PHButton("Suspend account", kind: .dark) { showSuspend = true }
                            }
                            PHButton("Send warning", kind: .secondary) { showWarning = true }
                        }
                        .padding(.top, PHSpacing.s)
                    }
                }
                .padding(PHSpacing.l)
            } else {
                ProgressView().padding(.top, PHSpacing.xxl)
            }
        }
        .phScreenBackground()
        .navigationTitle("User")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .fullScreenCover(isPresented: $showDocument) {
            AdminDocumentViewer(title: "Commercial registration", url: user?.documentURL ?? "")
        }
        .sheet(isPresented: $showSuspend) {
            if let user {
                AdminSuspendSheet(user: user) { until, reason in
                    try await suspend(user, until: until, reason: reason)
                }
            }
        }
        .sheet(isPresented: $showWarning) {
            if let user {
                AdminReasonSheet(title: "Send warning",
                                 message: "\(user.name) gets this as a notification. Warnings are counted on their account.",
                                 actionTitle: "Send",
                                 placeholder: "e.g. Please keep messages respectful") { reason in
                    try await warn(user, reason: reason)
                }
            }
        }
        .sheet(isPresented: $showReinstate) {
            if let user {
                AdminReasonSheet(title: "Reinstate account",
                                 message: "\(user.name) can use PearlHunt again straight away.",
                                 actionTitle: "Reinstate",
                                 isDestructive: false,
                                 placeholder: "e.g. Appeal accepted") { reason in
                    try await reinstate(user, reason: reason)
                }
            }
        }
    }

    private func firstName(_ user: AdminUserRow) -> String {
        user.name.split(separator: " ").first.map(String.init) ?? user.name
    }

    private func header(_ user: AdminUserRow) -> some View {
        HStack(spacing: 14) {
            ChatAvatar(name: user.name, seed: user.id, photoURL: user.photoURL, size: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(user.name).font(.phTitle2).foregroundStyle(Color.phInk)
                Text([user.role.displayName,
                      user.joined.map { "joined \($0.formatted(.dateTime.month(.abbreviated).year()))" }]
                        .compactMap { $0 }.joined(separator: " · "))
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
                if !user.email.isEmpty {
                    Text(user.email).font(.phFootnote).foregroundStyle(Color.phInk2).textSelection(.enabled)
                }
                if user.role == .admin {
                    AdminPill(text: "Admin")
                } else {
                    AdminPill(text: user.statusText, tone: user.statusTone)
                }
            }
            Spacer()
        }
    }

    private func stats(_ user: AdminUserRow) -> some View {
        HStack(spacing: 10) {
            statBox(bookingCount.map(String.init) ?? "–", "Bookings")
            statBox(reportCount.map(String.init) ?? "–", "Reports")
            statBox("\(user.warningCount)", "Warnings")
        }
    }

    private func statBox(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.phTitle1).foregroundStyle(Color.phInk)
            Text(label).font(.phFootnote).foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .phCard(padding: PHSpacing.s)
        .accessibilityElement(children: .combine)
    }

    // MARK: Loading and actions

    private func load() async {
        let db = AdminService.db
        if let snapshot = try? await db.collection(FirestoreCollections.users).document(userId).getDocument(),
           let data = snapshot.data() {
            initial = AdminUserRow(id: userId, data: data)
        }
        bookingCount = try? await AdminService.count(
            db.collection(FirestoreCollections.bookings).whereField("userId", isEqualTo: userId))
        if let snapshot = try? await db.collection(FirestoreCollections.reports)
            .whereField("reportedUserId", isEqualTo: userId).getDocuments() {
            reports = snapshot.documents
                .map { AdminReportItem(id: $0.documentID, data: $0.data()) }
                .sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
            reportCount = reports.count
        } else {
            reportCount = 0
        }
    }

    private func suspend(_ user: AdminUserRow, until: Date?, reason: String) async throws {
        let admin = try AdminService.requireAdmin(session)
        guard user.id != admin.id, user.role != .admin else { return }
        let batch = AdminService.db.batch()
        batch.updateData([
            "accountStatus": "suspended",
            "suspendedUntil": until.map { Timestamp(date: $0) as Any } ?? FieldValue.delete(),
            "suspensionReason": reason,
            "suspendedAt": Timestamp(date: .now)
        ], forDocument: AdminService.db.collection(FirestoreCollections.users).document(user.id))
        let length = until.map { "until \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "permanently"
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: .userSuspended,
                           targetId: user.id, targetName: user.name, reason: "\(reason) (\(length))")
        try await batch.commit()
        await AdminService.notify(user.id, kind: .account, title: "Your account is suspended \(length)", body: reason)
        await refreshAfterChange()
    }

    private func warn(_ user: AdminUserRow, reason: String) async throws {
        let admin = try AdminService.requireAdmin(session)
        let batch = AdminService.db.batch()
        batch.updateData([
            "warningCount": FieldValue.increment(Int64(1)),
            "lastWarning": reason,
            "lastWarningAt": Timestamp(date: .now)
        ], forDocument: AdminService.db.collection(FirestoreCollections.users).document(user.id))
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: .userWarned,
                           targetId: user.id, targetName: user.name, reason: reason)
        try await batch.commit()
        await AdminService.notify(user.id, kind: .account, title: "A warning from the PearlHunt team", body: reason)
        await refreshAfterChange()
    }

    private func reinstate(_ user: AdminUserRow, reason: String) async throws {
        let admin = try AdminService.requireAdmin(session)
        let batch = AdminService.db.batch()
        batch.updateData([
            "accountStatus": "active",
            "suspendedUntil": FieldValue.delete(),
            "suspensionReason": FieldValue.delete()
        ], forDocument: AdminService.db.collection(FirestoreCollections.users).document(user.id))
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: .userReinstated,
                           targetId: user.id, targetName: user.name, reason: reason)
        try await batch.commit()
        await AdminService.notify(user.id, kind: .account, title: "Your account is active again",
                                  body: "You can use PearlHunt as usual.")
        await refreshAfterChange()
    }

    private func refreshAfterChange() async {
        await load()
        if let initial { onChange(initial) }
    }
}

// MARK: - Suspend dialog

struct AdminSuspendSheet: View {
    @Environment(\.dismiss) private var dismiss
    let user: AdminUserRow
    let onSuspend: (Date?, String) async throws -> Void

    private enum Length: String, CaseIterable, Identifiable {
        case day = "24 hours", week = "7 days", month = "30 days", permanent = "Permanent"
        var id: String { rawValue }
        var endDate: Date? {
            switch self {
            case .day: Date.now.addingTimeInterval(24 * 3600)
            case .week: Date.now.addingTimeInterval(7 * 24 * 3600)
            case .month: Date.now.addingTimeInterval(30 * 24 * 3600)
            case .permanent: nil
            }
        }
    }

    /// Starts with the admin's default (Settings → Admin tools).
    @State private var length: Length = Length(rawValue: UserDefaults.standard.string(forKey: RoleSettingsKeys.adminDefaultSuspension) ?? "") ?? .week
    @State private var reason = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var trimmed: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 10) {
                        ChatAvatar(name: user.name, seed: user.id, photoURL: user.photoURL, size: 52)
                        Text("Suspend \(user.name)?").font(.phTitle2).multilineTextAlignment(.center)
                        Text("They won't be able to use PearlHunt until the suspension ends or you reinstate them. Saved in the audit log.")
                            .font(.phFootnote).foregroundStyle(Color.phInk2).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                Section("Duration") {
                    Picker("Duration", selection: $length) {
                        ForEach(Length.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section("Reason (required)") {
                    TextField("e.g. Repeated spam in group chats", text: $reason, axis: .vertical)
                        .lineLimit(2...5)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(Color.phBrand)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Suspend account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isSaving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Suspend", role: .destructive) { save() }
                        .disabled(trimmed.isEmpty || isSaving)
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
        .tint(.phBrand)
    }

    private func save() {
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await onSuspend(length.endDate, trimmed)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isSaving = false
        }
    }
}
