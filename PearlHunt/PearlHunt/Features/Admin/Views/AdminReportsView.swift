import SwiftUI
import FirebaseFirestore

// F9 · Admin — Reports tab. Everything people reported, grouped by what was reported:
//  • Listings (F1)          `reports` with targetType "listing" → dismiss, or archive the listing
//  • Reviews & replies (F7) handled by the Reviews team's ReviewReportsAdminView
//  • Posts & comments (F8)  `communityPosts/{id}/reports/{uid}` (and the same under comments)
//                           → dismiss, or remove the post / comment
//  • Messages (F6)          `reports` with targetType "message" → dismiss, or remove the message
//  • People (F6)            `reports` with targetType "user" → dismiss, or warn / suspend them

enum AdminReportKind: String, CaseIterable, Identifiable {
    case listing, review, post, comment, message, user
    var id: String { rawValue }

    var label: String {
        switch self {
        case .listing: "Listing"
        case .review: "Review"
        case .post: "Post"
        case .comment: "Comment"
        case .message: "Message"
        case .user: "Person"
        }
    }

    var systemImage: String {
        switch self {
        case .listing: "storefront"
        case .review: "star.bubble"
        case .post: "text.bubble"
        case .comment: "bubble.left"
        case .message: "message"
        case .user: "person"
        }
    }

    var tone: AdminPill.Tone {
        switch self {
        case .listing: .warning
        case .review: .success
        case .post, .comment: .neutral
        case .message, .user: .brand
        }
    }
}

/// One report from the shared `reports` collection (listings, messages, people).
struct AdminReportItem: Identifiable, Hashable {
    let id: String
    let kind: AdminReportKind
    let targetId: String
    let reason: String
    let details: String
    let status: String
    let createdAt: Date?
    let reportedUserId: String
    let reportedUserName: String
    let conversationId: String
    let messageText: String
    let photoURL: String

    init(id: String, data: [String: Any]) {
        self.id = id
        kind = AdminReportKind(rawValue: data.adminString("targetType")) ?? .listing
        targetId = data.adminString("targetId")
        reason = data.adminString("reason").isEmpty ? "No reason given" : data.adminString("reason")
        details = data.adminString("details")
        status = data.adminString("status").isEmpty ? "open" : data.adminString("status")
        createdAt = data.adminDate("createdAt")
        reportedUserId = data.adminString("reportedUserId")
        reportedUserName = data.adminString("reportedUserName")
        conversationId = data.adminString("conversationId")
        messageText = data.adminString("messageText")
        photoURL = data.adminString("photoURL")
    }
}

/// Everything reported about one thing (one listing, one post, one person, …).
struct AdminReportGroup: Identifiable, Hashable {
    let kind: AdminReportKind
    let targetId: String
    var title: String
    var subtitle: String = ""
    var reportedUserId: String = ""
    var reportedUserName: String = ""
    var reasons: [String] = []
    var details: [String] = []
    var latest: Date?
    /// Paths of the report documents, so they can be closed or deleted.
    var reportPaths: [String] = []
    // Messages
    var conversationId: String = ""
    var messageText: String = ""
    var photoURL: String = ""
    // Posts and comments
    var postId: String = ""
    var commentId: String = ""

    var id: String { kind.rawValue + "/" + targetId }
    var count: Int { reportPaths.count }

    /// The reason given most often.
    var topReason: String {
        let counts = Dictionary(grouping: reasons, by: { $0 }).mapValues(\.count)
        return counts.max { $0.value < $1.value }?.key ?? "No reason given"
    }
}

/// The Reports tab.
struct AdminReportsView: View {
    var body: some View {
        NavigationStack {
            AdminReportsList()
        }
        .tint(.phBrand)
    }
}

/// The reports list (also opened from the Dashboard, inside its navigation).
struct AdminReportsList: View {
    @Environment(ReviewsStore.self) private var reviewsStore
    @Environment(SessionStore.self) private var session

    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", listings = "Listings", reviews = "Reviews", posts = "Posts", messages = "Messages", people = "People"
        var id: String { rawValue }
    }

    @State private var filter: Filter = .all
    @State private var groups: [AdminReportGroup] = []
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var showReviews = false

    private var reportedReviewCount: Int {
        reviewsStore.reportedReviews.reduce(0) { $0 + $1.reviewReportCount + $1.replyReportCount }
    }

    private var shown: [AdminReportGroup] {
        groups.filter { group in
            switch filter {
            case .all: true
            case .listings: group.kind == .listing
            case .reviews: false
            case .posts: group.kind == .post || group.kind == .comment
            case .messages: group.kind == .message
            case .people: group.kind == .user
            }
        }
    }

    var body: some View {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    filterBar

                    if filter == .all || filter == .reviews {
                        Button { showReviews = true } label: {
                            HStack(spacing: 12) {
                                AdminIcon(systemImage: "star.bubble")
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Reported reviews & replies").font(.phHeadline).foregroundStyle(Color.phInk)
                                    Text(reportedReviewCount == 0 ? "Nothing waiting" : "\(reportedReviewCount) report\(reportedReviewCount == 1 ? "" : "s") waiting")
                                        .font(.phFootnote).foregroundStyle(Color.phInk2)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.phInk3)
                            }
                            .padding(PHSpacing.m)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .phCard(padding: 0)
                    }

                    if let errorMessage {
                        AdminLoadError(message: errorMessage) { Task { await load() } }
                    } else if isLoading && !loaded {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                    } else if filter != .reviews && shown.isEmpty {
                        ContentUnavailableView("No open reports", systemImage: "flag.slash",
                                               description: Text("Reports from explorers and providers appear here."))
                            .padding(.top, PHSpacing.l)
                    }

                    ForEach(shown) { group in
                        NavigationLink {
                            AdminReportDetailView(group: group) { closed in
                                groups.removeAll { $0.id == closed }
                            }
                        } label: {
                            card(group)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .navigationTitle("Reports")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    let total = groups.reduce(0) { $0 + $1.count } + reportedReviewCount
                    if total > 0 {
                        Text("\(total)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.phInk, in: Capsule())
                            .accessibilityLabel("\(total) open reports")
                    }
                }
            }
            .task { if !loaded { await load() } }
            .refreshable { await load() }
            .sheet(isPresented: $showReviews, onDismiss: { Task { await loadReviewReports() } }) {
                ReviewReportsAdminView()
            }
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(Filter.allCases) { item in
                    Button(item.rawValue) { filter = item }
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
    }

    private func card(_ group: AdminReportGroup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                AdminPill(text: group.kind.label, tone: group.kind.tone)
                Text(group.title).font(.phHeadline).foregroundStyle(Color.phInk).lineLimit(1)
                Spacer()
                Text("\(group.count) report\(group.count == 1 ? "" : "s")")
                    .font(.phFootnote.weight(.semibold)).foregroundStyle(Color.phBrand)
            }
            Text("Reason: \(group.topReason)").font(.phFootnote).foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard()
        .accessibilityElement(children: .combine)
    }

    // MARK: Loading

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            var result: [AdminReportGroup] = []
            result += try await loadSharedReports()
            result += try await loadCommunityReports()
            groups = result.sorted {
                if $0.count != $1.count { return $0.count > $1.count }
                return ($0.latest ?? .distantPast) > ($1.latest ?? .distantPast)
            }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load reports. \(error.localizedDescription)"
        }
        await loadReviewReports()
    }

    private func loadReviewReports() async {
        if let actor = ReviewActor(user: session.currentUser) {
            await reviewsStore.loadReportedReviews(actor: actor)
        }
    }

    /// Open listing, message and person reports (`reports`).
    private func loadSharedReports() async throws -> [AdminReportGroup] {
        let db = AdminService.db
        let snapshot = try await db.collection(FirestoreCollections.reports)
            .whereField("status", isEqualTo: "open").getDocuments()
        let items = snapshot.documents.map { AdminReportItem(id: $0.documentID, data: $0.data()) }
        let grouped = Dictionary(grouping: items.filter { !$0.targetId.isEmpty }) { "\($0.kind.rawValue)/\($0.targetId)" }

        // Listing titles, read once per reported listing.
        var listingTitles: [String: (String, String)] = [:]
        for id in Set(items.filter { $0.kind == .listing }.map(\.targetId)) {
            let data = (try? await db.collection(FirestoreCollections.listings).document(id).getDocument())?.data() ?? [:]
            listingTitles[id] = (data.adminString("title"), data.adminString("providerId"))
        }

        return grouped.values.compactMap { reports in
            guard let first = reports.first else { return nil }
            var group = AdminReportGroup(kind: first.kind, targetId: first.targetId, title: "")
            group.reasons = reports.map(\.reason)
            group.details = reports.map(\.details).filter { !$0.isEmpty }
            group.latest = reports.compactMap(\.createdAt).max()
            group.reportPaths = reports.map { "\(FirestoreCollections.reports)/\($0.id)" }
            group.reportedUserId = first.reportedUserId
            group.reportedUserName = first.reportedUserName
            switch first.kind {
            case .listing:
                let info = listingTitles[first.targetId]
                group.title = (info?.0).flatMap { $0.isEmpty ? nil : $0 } ?? "Removed listing"
                group.reportedUserId = info?.1 ?? ""
            case .message:
                group.title = first.messageText.isEmpty ? "Photo message" : first.messageText
                group.subtitle = "Sent by \(first.reportedUserName)"
                group.conversationId = first.conversationId
                group.messageText = first.messageText
                group.photoURL = first.photoURL
            case .user:
                group.title = first.reportedUserName.isEmpty ? "PearlHunt member" : first.reportedUserName
            default:
                group.title = first.targetId
            }
            return group
        }
    }

    /// Reported posts and comments (F8 keeps one report per person under each post / comment).
    /// A collection-group read finds every `reports` subcollection; the shared `reports`
    /// collection has the same name, so those documents are skipped here.
    private func loadCommunityReports() async throws -> [AdminReportGroup] {
        let db = AdminService.db
        let snapshot = try await db.collectionGroup("reports").getDocuments()
        var byTarget: [String: AdminReportGroup] = [:]

        for document in snapshot.documents {
            let parts = document.reference.path.split(separator: "/").map(String.init)
            guard parts.first == FirestoreCollections.communityPosts else { continue }
            let data = document.data()
            let reason = data.adminString("reason").isEmpty ? "No reason given" : data.adminString("reason")
            let date = data.adminDate("createdAt")

            if parts.count == 4 {           // communityPosts/{post}/reports/{uid}
                let postId = parts[1]
                var group = byTarget["post/\(postId)"] ?? AdminReportGroup(kind: .post, targetId: postId, title: "Community post")
                group.postId = postId
                group.reasons.append(reason)
                group.reportPaths.append(document.reference.path)
                group.latest = max(group.latest ?? .distantPast, date ?? .distantPast)
                byTarget["post/\(postId)"] = group
            } else if parts.count == 6 {    // communityPosts/{post}/comments/{comment}/reports/{uid}
                let postId = parts[1], commentId = parts[3]
                let key = "comment/\(commentId)"
                var group = byTarget[key] ?? AdminReportGroup(kind: .comment, targetId: commentId, title: "Comment")
                group.postId = postId
                group.commentId = commentId
                group.reasons.append(reason)
                group.reportPaths.append(document.reference.path)
                group.latest = max(group.latest ?? .distantPast, date ?? .distantPast)
                byTarget[key] = group
            }
        }

        // What was posted (one read per reported post / comment).
        for (key, var group) in byTarget {
            let path = group.kind == .post
                ? "\(FirestoreCollections.communityPosts)/\(group.postId)"
                : "\(FirestoreCollections.communityPosts)/\(group.postId)/comments/\(group.commentId)"
            guard let data = (try? await db.document(path).getDocument())?.data() else {
                byTarget[key] = nil          // already deleted: nothing left to moderate
                continue
            }
            if group.kind == .post {
                let caption = data.adminString("caption")
                let event = data.adminString("eventName")
                group.title = !caption.isEmpty ? caption : (!event.isEmpty ? event : "Community post")
                group.reportedUserName = data.adminString("name")
            } else {
                if data["deleted"] as? Bool == true { byTarget[key] = nil; continue }
                group.title = data.adminString("text").isEmpty ? "Comment" : data.adminString("text")
                group.reportedUserName = data.adminString("authorName")
            }
            group.reportedUserId = data.adminString("authorID")
            group.subtitle = "By \(group.reportedUserName.isEmpty ? "a member" : group.reportedUserName)"
            byTarget[key] = group
        }
        return Array(byTarget.values)
    }
}

// MARK: - One reported thing

struct AdminReportDetailView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    let group: AdminReportGroup
    var onClosed: (String) -> Void = { _ in }

    private enum Decision: String, CaseIterable, Identifiable {
        case dismiss, remove
        var id: String { rawValue }
    }

    @State private var decision: Decision = .dismiss
    @State private var reason = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var removeTitle: String {
        switch group.kind {
        case .listing: "Archive listing"
        case .post: "Remove post"
        case .comment: "Remove comment"
        case .message: "Remove message"
        default: "Remove"
        }
    }

    /// People reports have no content to remove: the admin dismisses them or acts on the person.
    private var canRemove: Bool { group.kind != .user && group.kind != .review }

    private var trimmed: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                content

                Label("Reported \(group.count) time\(group.count == 1 ? "" : "s") · \(group.topReason)", systemImage: "flag")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)

                if !group.details.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("WHAT REPORTERS SAID").phOverline()
                        ForEach(group.details, id: \.self) { detail in
                            Text("“\(detail)”").font(.phSubhead).foregroundStyle(Color.phInk)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .phCard()
                }

                if !group.reportedUserId.isEmpty {
                    NavigationLink {
                        AdminUserDetailView(userId: group.reportedUserId, initial: nil)
                    } label: {
                        AdminMenuRow(title: group.kind == .listing ? "View provider" : "View \(firstName) — warn or suspend",
                                     systemImage: "person.crop.circle")
                    }
                    .buttonStyle(.plain)
                    .phCard(padding: 0)
                }

                Text("ACTION").phOverline()
                Picker("Action", selection: $decision) {
                    Text("Dismiss report").tag(Decision.dismiss)
                    if canRemove { Text(removeTitle).tag(Decision.remove) }
                }
                .pickerStyle(.segmented)

                Text("Reason (required)").font(.phSubhead.weight(.semibold))
                TextField("Why are you taking this action?", text: $reason, axis: .vertical)
                    .lineLimit(3...6)
                    .padding(PHSpacing.s)
                    .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).stroke(Color.phLine))

                Label(decision == .dismiss
                      ? "The report is closed and the content stays up. Saved in the audit log."
                      : (group.kind == .listing
                         ? "The listing is hidden from explorers but kept for the record. The provider is notified. Saved in the audit log."
                         : "The content is removed for everyone and the author is notified. Saved in the audit log."),
                      systemImage: "info.circle")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
                    .padding(PHSpacing.s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.phSand.opacity(0.6), in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Report detail")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PHButton("Apply action", isLoading: isSaving) { Task { await apply() } }
                .disabled(trimmed.isEmpty || isSaving)
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.s)
                .background(Color.phBackground)
        }
    }

    private var firstName: String {
        group.reportedUserName.split(separator: " ").first.map(String.init) ?? "this person"
    }

    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AdminPill(text: group.kind.label, tone: group.kind.tone)
                if !group.subtitle.isEmpty {
                    Text(group.subtitle).font(.phFootnote).foregroundStyle(Color.phInk2)
                }
            }
            Text(group.title)
                .font(group.kind == .listing || group.kind == .user ? .phTitle2 : .phBody)
                .foregroundStyle(Color.phInk)
            if group.kind == .message && !group.photoURL.isEmpty {
                AdminRemoteImage(url: group.photoURL, height: 160)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PHSpacing.m)
        .background(Color.phSand.opacity(0.6), in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
    }

    // MARK: Apply

    private func apply() async {
        isSaving = true
        defer { isSaving = false }
        do {
            let admin = try AdminService.requireAdmin(session)
            let db = AdminService.db
            let batch = db.batch()
            let removing = decision == .remove && canRemove

            // 1. Close the reports.
            for path in group.reportPaths {
                let ref = db.document(path)
                if path.hasPrefix(FirestoreCollections.reports + "/") {
                    batch.updateData([
                        "status": removing ? "resolved" : "dismissed",
                        "adminNote": trimmed,
                        "reviewedBy": admin.id,
                        "reviewedAt": Timestamp(date: .now)
                    ], forDocument: ref)
                } else {
                    // F8 counts its report documents to hide content, so a decided report is deleted.
                    batch.deleteDocument(ref)
                }
            }

            // 2. Remove the content.
            var action: AdminAction = .reportDismissed
            if removing {
                switch group.kind {
                case .listing:
                    batch.updateData([
                        "status": ListingStatus.archived.rawValue,
                        "adminNote": trimmed,
                        "reviewedAt": Timestamp(date: .now)
                    ], forDocument: db.collection(FirestoreCollections.listings).document(group.targetId))
                    action = .listingArchived
                case .post:
                    batch.deleteDocument(db.collection(FirestoreCollections.communityPosts).document(group.postId))
                    action = .postRemoved
                case .comment:
                    batch.updateData(["deleted": true, "text": "", "edited": false],
                                     forDocument: db.document("\(FirestoreCollections.communityPosts)/\(group.postId)/comments/\(group.commentId)"))
                    action = .commentRemoved
                case .message:
                    if !group.conversationId.isEmpty {
                        batch.updateData([
                            "deletedAt": Timestamp(date: .now),
                            "text": "",
                            "photoURL": FieldValue.delete(),
                            "activity": FieldValue.delete(),
                            "replyTo": FieldValue.delete()
                        ], forDocument: db.collection(ChatCollections.conversations).document(group.conversationId)
                            .collection(ChatCollections.messages).document(group.targetId))
                    }
                    action = .messageRemoved
                default:
                    break
                }
            }

            let targetName: String = switch action {
            case .postRemoved, .commentRemoved, .messageRemoved: group.reportedUserName
            default: group.title
            }
            AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: action,
                               targetId: group.targetId, targetName: String(targetName.prefix(80)), reason: trimmed)
            try await batch.commit()

            if removing && !group.reportedUserId.isEmpty {
                let what = group.kind == .listing ? "Your listing “\(group.title)” was archived" : "Your \(group.kind.label.lowercased()) was removed"
                await AdminService.notify(group.reportedUserId, kind: .account, title: what, body: trimmed)
            }
            onClosed(group.id)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
