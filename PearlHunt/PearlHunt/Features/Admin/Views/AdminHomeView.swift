import SwiftUI
import FirebaseFirestore

/// F9 · Admin Approval, Moderation & User Management — Home tab (Dashboard).
/// Counts are read with cheap count queries (1 read per 1,000 documents), each time the
/// dashboard shows and on pull to refresh, so the dashboard doesn't use up the Firebase quota.
struct AdminHomeView: View {
    @Environment(SessionStore.self) private var session
    @Environment(ReviewsStore.self) private var reviewsStore

    @State private var pendingListings: [Listing] = []
    @State private var openReports: Int?
    @State private var totalUsers: Int?
    @State private var suspendedUsers: Int?
    @State private var pendingAccounts: Int?
    @State private var pendingEvents: Int?
    @State private var loaded = false
    @State private var isLoading = false
    @State private var errorMessage: String?

    private let columns = [GridItem(.flexible(), spacing: PHSpacing.s), GridItem(.flexible(), spacing: PHSpacing.s)]

    private var reviewReports: Int {
        reviewsStore.reportedReviews.reduce(0) { $0 + $1.reviewReportCount + $1.replyReportCount }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.l) {
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("PearlHunt Admin").font(.phSubhead).foregroundStyle(Color.phInk2)
                            Text("Dashboard").font(.phDisplay).foregroundStyle(Color.phInk)
                        }
                        Spacer()
                        // F5 settings (edit profile, appearance, accessibility, account, help, log out).
                        // Admins have no Account tab, so Settings lives here.
                        NavigationLink {
                            SettingsMainView()
                                .phScreenBackground()
                                .navigationTitle("Settings")
                                .navigationBarTitleDisplayMode(.inline)
                        } label: {
                            Image(systemName: "gearshape")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(Color.phInk)
                                .frame(width: 44, height: 44)
                                .background(Color.phSurface, in: Circle())
                                .overlay(Circle().stroke(Color.phLine))
                        }
                        .accessibilityLabel("Settings")
                    }

                    LazyVGrid(columns: columns, spacing: PHSpacing.s) {
                        metric(loaded ? pendingListings.count : nil, "pending listings", tint: .phWarning)
                        metric(openReports.map { $0 + reviewReports }, "open reports", tint: .phBrand)
                        metric(totalUsers.map { max(0, $0 - (suspendedUsers ?? 0)) }, "active users", tint: .phInk)
                        metric(suspendedUsers, "suspended", tint: .phInk)
                    }

                    if let errorMessage {
                        AdminLoadError(message: errorMessage) { Task { await load() } }
                    }

                    Text("NEEDS ATTENTION").phOverline()
                    attention

                    VStack(spacing: 0) {
                        // F6: the admin's own chats (people they messaged from Users or Reports).
                        NavigationLink {
                            MessagesListView()
                                .navigationTitle("Messages")
                        } label: {
                            HStack(spacing: 0) {
                                AdminMenuRow(title: "Messages", systemImage: "bubble.left.and.bubble.right")
                            }
                            .overlay(alignment: .topLeading) {
                                UnreadMessagesDot().offset(x: 46, y: 12)
                            }
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminAccountApprovalsView() } label: {
                            AdminMenuRow(title: "Account approvals", systemImage: "person.badge.clock", count: pendingAccounts)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminEventsView() } label: {
                            AdminMenuRow(title: "Community events", systemImage: "calendar.badge.checkmark", count: pendingEvents)
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminBadgesView() } label: {
                            AdminMenuRow(title: "Badges", systemImage: "rosette")
                        }
                        Divider().overlay(Color.phLine)
                        NavigationLink { AdminCategoriesView() } label: {
                            AdminMenuRow(title: "Categories", systemImage: "square.grid.2x2")
                        }
                    }
                    .buttonStyle(.plain)
                    .phCard(padding: 0)
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            // Runs again when the admin comes back from a queue, so counts match what they just did.
            .task { if !isLoading { await load() } }
            .refreshable { await load() }
        }
        .tint(.phBrand)
    }

    private func metric(_ value: Int?, _ label: String, tint: Color) -> some View {
        VStack(spacing: 4) {
            Text(value.map { $0.formatted() } ?? "–")
                .font(.system(.title, design: .rounded, weight: .heavy))
                .foregroundStyle(tint)
                .contentTransition(.numericText())
            Text(label).font(.phFootnote.weight(.semibold)).foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity, minHeight: 84)
        .phCard(padding: PHSpacing.s)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var attention: some View {
        let rows = attentionRows
        VStack(spacing: 0) {
            if rows.isEmpty {
                Label(loaded ? "All caught up — nothing waiting." : "Loading…", systemImage: "checkmark.seal")
                    .font(.phSubhead).foregroundStyle(Color.phInk2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(PHSpacing.m)
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { index, row in
                if index > 0 { Divider().overlay(Color.phLine) }
                NavigationLink { row.destination } label: {
                    HStack(spacing: 12) {
                        AdminIcon(systemImage: row.icon)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(row.title).font(.phHeadline).foregroundStyle(Color.phInk).lineLimit(2)
                            Text(row.subtitle).font(.phFootnote).foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                        AdminPill(text: row.pill, tone: row.tone)
                    }
                    .padding(PHSpacing.m)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .phCard(padding: 0)
    }

    private struct AttentionRow {
        let icon: String
        let title: String
        let subtitle: String
        let pill: String
        let tone: AdminPill.Tone
        let destination: AnyView
    }

    private var attentionRows: [AttentionRow] {
        var rows: [AttentionRow] = []
        if let oldest = pendingListings.first {
            let more = pendingListings.count > 1 ? " · +\(pendingListings.count - 1) more" : ""
            rows.append(AttentionRow(icon: "storefront", title: oldest.title,
                                     subtitle: "Waiting \(oldest.submittedAt.adminRelative.replacingOccurrences(of: " ago", with: ""))\(more)",
                                     pill: "Listing", tone: .warning,
                                     destination: AnyView(AdminListingReviewView(listing: oldest) { id in
                                         pendingListings.removeAll { $0.id == id }
                                     })))
        }
        let reports = (openReports ?? 0) + reviewReports
        if reports > 0 {
            rows.append(AttentionRow(icon: "flag", title: "\(reports) open report\(reports == 1 ? "" : "s")",
                                     subtitle: "Listings, reviews, posts, messages and people",
                                     pill: "Report", tone: .brand,
                                     destination: AnyView(AdminReportsList())))
        }
        if let accounts = pendingAccounts, accounts > 0 {
            rows.append(AttentionRow(icon: "person.badge.clock", title: "\(accounts) provider\(accounts == 1 ? "" : "s") waiting",
                                     subtitle: "Check their business details", pill: "Account", tone: .warning,
                                     destination: AnyView(AdminAccountApprovalsView())))
        }
        if let events = pendingEvents, events > 0 {
            rows.append(AttentionRow(icon: "calendar.badge.clock", title: "\(events) event\(events == 1 ? "" : "s") to check",
                                     subtitle: "From community hosts", pill: "Event", tone: .brand,
                                     destination: AnyView(AdminEventsView())))
        }
        return rows
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        let db = AdminService.db
        var failed: [String] = []

        do {
            let snapshot = try await db.collection(FirestoreCollections.listings)
                .whereField("status", isEqualTo: ListingStatus.pending.rawValue).getDocuments()
            pendingListings = snapshot.documents.compactMap { try? $0.data(as: Listing.self) }
                .sorted { $0.submittedAt < $1.submittedAt }
        } catch { failed.append("listings") }

        do {
            openReports = try await AdminService.count(
                db.collection(FirestoreCollections.reports).whereField("status", isEqualTo: "open"))
        } catch { failed.append("reports") }

        do {
            totalUsers = try await AdminService.count(db.collection(FirestoreCollections.users))
            suspendedUsers = try await AdminService.count(
                db.collection(FirestoreCollections.users).whereField("accountStatus", isEqualTo: "suspended"))
            pendingAccounts = try await AdminService.count(
                db.collection(FirestoreCollections.users).whereField("providerStatus", isEqualTo: ProviderStatus.pending.rawValue))
        } catch { failed.append("users") }

        do {
            pendingEvents = try await AdminService.count(
                db.collection(AdminCollections.events).whereField("verificationStatus", isEqualTo: "pending"))
        } catch { failed.append("events") }

        if let actor = ReviewActor(user: session.currentUser) {
            await reviewsStore.loadReportedReviews(actor: actor)
        }

        errorMessage = failed.isEmpty ? nil : "Couldn't load \(failed.joined(separator: ", ")). Pull down to try again."
    }
}

/// Categories are a fixed list shared by listings (F2) and the Hobby Log (F4), so admins can
/// see them but not change them (see the final feature list, F9 changes).
struct AdminCategoriesView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text("Categories are shared by listings and the Hobby Log, so they stay the same across the app.")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
                VStack(spacing: 0) {
                    ForEach(Array(ActivityCategory.allCases.enumerated()), id: \.element.id) { index, category in
                        if index > 0 { Divider().overlay(Color.phLine) }
                        HStack(spacing: 12) {
                            AdminIcon(systemImage: category.symbol)
                            Text(category.rawValue).font(.phHeadline).foregroundStyle(Color.phInk)
                            Spacer()
                        }
                        .padding(PHSpacing.m)
                    }
                }
                .phCard(padding: 0)
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Categories")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    AdminHomeView()
        .environment(SessionStore())
        .environment(ReviewsStore())
}
