import SwiftUI
import FirebaseFirestore

// F9 · Admin Approval, Moderation & User Management
// F10 · Community Event Verification & Badge Management (admin side)
//
// Shared pieces for every admin screen: collection names, the audit log, notifications,
// and small UI parts (status pills, icon circles, the reason sheet).
//
// To keep Firebase reads low, admin screens load once when they open (and on pull to refresh).
// Nothing here keeps a live listener open.

/// Collections only the admin uses (everything else comes from `FirestoreCollections`).
enum AdminCollections {
    static let auditLogs = "auditLogs"   // every admin action (F9)
    static let events = "events"         // community events from hosts (F10)
}

// MARK: - Actions every admin screen uses

@MainActor
enum AdminService {
    static var db: Firestore { Firestore.firestore() }

    /// The signed-in admin, or an error if someone else somehow opens an admin screen.
    static func requireAdmin(_ session: SessionStore) throws -> (id: String, name: String) {
        guard let user = session.currentUser, user.role == .admin, let id = user.id else {
            throw AdminError.notAdmin
        }
        return (id, user.fullName)
    }

    /// Adds one line to the audit log inside the same batch as the change it describes,
    /// so the change and its log entry are saved together (or not at all).
    static func audit(_ batch: WriteBatch, adminId: String, adminName: String,
                      action: AdminAction, targetId: String, targetName: String, reason: String = "") {
        batch.setData([
            "actorId": adminId,
            "actorName": adminName,
            "action": action.rawValue,
            "targetId": targetId,
            "targetName": targetName,
            "notes": reason,
            "createdAt": FieldValue.serverTimestamp()
        ], forDocument: db.collection(AdminCollections.auditLogs).document())
    }

    /// Puts a notification in the person's inbox (the bell on their Profile).
    /// Never blocks the admin action: if it fails, the decision is still saved.
    static func notify(_ uid: String, kind: AppNotification.Kind, title: String, body: String) async {
        guard !uid.isEmpty else { return }
        try? await NotificationService().send(to: uid, kind: kind, title: title, body: body)
    }

    /// Cheap counting: 1 read per 1,000 documents instead of reading every document.
    static func count(_ query: Query) async throws -> Int {
        try await query.count.getAggregation(source: .server).count.intValue
    }
}

enum AdminError: LocalizedError {
    case notAdmin
    case missingReason

    var errorDescription: String? {
        switch self {
        case .notAdmin: "Sign in with an admin account to do this."
        case .missingReason: "Please give a reason."
        }
    }
}

/// What the audit log records. The raw value is what's saved in Firestore.
enum AdminAction: String, CaseIterable {
    case listingApproved = "LISTING_APPROVED"
    case listingRejected = "LISTING_REJECTED"
    case listingArchived = "LISTING_ARCHIVED"
    case accountApproved = "ACCOUNT_APPROVED"
    case accountRejected = "ACCOUNT_REJECTED"
    case reportDismissed = "REPORT_DISMISSED"
    case postRemoved = "POST_REMOVED"
    case commentRemoved = "COMMENT_REMOVED"
    case messageRemoved = "MESSAGE_REMOVED"
    case userWarned = "USER_WARNED"
    case userSuspended = "USER_SUSPENDED"
    case userReinstated = "USER_REINSTATED"
    case eventVerified = "EVENT_VERIFIED"
    case eventChangesRequested = "EVENT_CHANGES_REQUESTED"
    case eventRejected = "EVENT_REJECTED"
    case badgeAwarded = "BADGE_AWARDED"
    case badgeRevoked = "BADGE_REVOKED"

    /// "Approved listing", "Suspended account", … (shown in the audit log).
    var label: String {
        switch self {
        case .listingApproved: "Approved listing"
        case .listingRejected: "Rejected listing"
        case .listingArchived: "Archived listing"
        case .accountApproved: "Approved account"
        case .accountRejected: "Rejected account"
        case .reportDismissed: "Dismissed report on"
        case .postRemoved: "Removed post by"
        case .commentRemoved: "Removed comment by"
        case .messageRemoved: "Removed message from"
        case .userWarned: "Warned"
        case .userSuspended: "Suspended account"
        case .userReinstated: "Reinstated account"
        case .eventVerified: "Verified event"
        case .eventChangesRequested: "Asked for changes to event"
        case .eventRejected: "Rejected event"
        case .badgeAwarded: "Gave a badge to"
        case .badgeRevoked: "Took a badge from"
        }
    }

    var systemImage: String {
        switch self {
        case .listingApproved, .accountApproved, .eventVerified, .userReinstated: "checkmark.circle"
        case .listingRejected, .accountRejected, .eventRejected: "xmark.circle"
        case .listingArchived: "archivebox"
        case .reportDismissed: "flag.slash"
        case .postRemoved, .commentRemoved, .messageRemoved: "trash"
        case .userWarned: "exclamationmark.bubble"
        case .userSuspended: "hand.raised"
        case .eventChangesRequested: "arrow.uturn.backward.circle"
        case .badgeAwarded: "rosette"
        case .badgeRevoked: "minus.circle"
        }
    }
}

// MARK: - Small shared views

/// A coloured status label: "Pending", "Active", "Suspended", …
struct AdminPill: View {
    enum Tone { case warning, success, brand, neutral }
    let text: String
    var tone: Tone = .neutral

    private var colors: (Color, Color) {
        switch tone {
        case .warning: (.phWarning, .phWarningTint)
        case .success: (.phSuccess, .phSuccessTint)
        case .brand: (.phBrand, .phBrandTint)
        case .neutral: (.phInk2, .phSand)
        }
    }

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(colors.0)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(colors.1, in: RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
    }
}

/// The round sand-coloured icon used on admin rows.
struct AdminIcon: View {
    let systemImage: String
    var tint: Color = .phInk

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: 42, height: 42)
            .background(Color.phSand, in: Circle())
            .accessibilityHidden(true)
    }
}

/// A row in a menu card: icon, title, optional count, chevron.
struct AdminMenuRow: View {
    let title: String
    let systemImage: String
    var count: Int? = nil

    var body: some View {
        HStack(spacing: 12) {
            AdminIcon(systemImage: systemImage)
            Text(title).font(.phHeadline).foregroundStyle(Color.phInk)
            Spacer()
            if let count, count > 0 {
                Text(count.formatted()).font(.phSubhead).foregroundStyle(Color.phInk2)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.phInk3)
        }
        .padding(.horizontal, PHSpacing.m)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A label/value line inside a details card ("Category · Painting").
struct AdminDetailRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.phSubhead).foregroundStyle(Color.phInk2)
            Spacer(minLength: 16)
            Text(value.isEmpty ? "—" : value)
                .font(.phSubhead.weight(.semibold))
                .foregroundStyle(Color.phInk)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, PHSpacing.m)
        .padding(.vertical, 13)
        .accessibilityElement(children: .combine)
    }
}

/// Shown when a screen couldn't load.
struct AdminLoadError: View {
    let message: String
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(message, systemImage: "exclamationmark.triangle")
                .font(.phFootnote)
                .foregroundStyle(Color.phBrand)
            if let retry {
                Button("Try again", action: retry)
                    .font(.phFootnote.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard()
    }
}

/// Asks the admin why. Every rejection, warning, suspension and removal needs a reason (F9),
/// because it's sent to the person and saved in the audit log.
struct AdminReasonSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let message: String
    let actionTitle: String
    var isDestructive = true
    var reasonRequired = true
    var placeholder = "Why are you taking this action?"
    let onConfirm: (String) async throws -> Void

    @State private var reason = ""
    @State private var isSaving = false
    @State private var errorMessage: String?
    @FocusState private var focused: Bool

    private var trimmed: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(message).font(.phSubhead).foregroundStyle(Color.phInk2)
                }
                Section(reasonRequired ? "Reason (required)" : "Note (optional)") {
                    TextField(placeholder, text: $reason, axis: .vertical)
                        .lineLimit(3...6)
                        .focused($focused)
                }
                Section {
                    Label("The person is notified, and this is saved in the audit log.", systemImage: "info.circle")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(Color.phBrand)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }.disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(actionTitle, role: isDestructive ? .destructive : nil) { save() }
                        .disabled(isSaving || (reasonRequired && trimmed.isEmpty))
                }
            }
            .interactiveDismissDisabled(isSaving)
            .onAppear { focused = true }
        }
        .presentationDetents([.medium, .large])
        .tint(.phBrand)
    }

    private func save() {
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await onConfirm(trimmed)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isSaving = false
        }
    }
}

/// A photo from a URL, used for listing photos, documents and event photos.
struct AdminRemoteImage: View {
    let url: String?
    var height: CGFloat = 180
    var placeholderSymbol = "photo"

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous)
                .fill(Color.phSand)
            if let url, let link = URL(string: url), !url.isEmpty {
                AsyncImage(url: link) { phase in
                    switch phase {
                    case .success(let image): image.resizable().scaledToFill()
                    case .failure: placeholder
                    default: ProgressView()
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
    }

    private var placeholder: some View {
        Image(systemName: placeholderSymbol)
            .font(.system(size: 34))
            .foregroundStyle(Color.phInk3)
    }
}

// MARK: - Helpers for reading Firestore documents

extension Dictionary where Key == String, Value == Any {
    func adminString(_ key: String) -> String { self[key] as? String ?? "" }
    func adminDate(_ key: String) -> Date? { (self[key] as? Timestamp)?.dateValue() }
    func adminInt(_ key: String) -> Int? {
        if let value = self[key] as? Int { return value }
        if let value = self[key] as? NSNumber { return value.intValue }
        return nil
    }
}

extension Date {
    /// "2 days ago", "5 min ago".
    var adminRelative: String {
        formatted(.relative(presentation: .named, unitsStyle: .abbreviated))
    }
}
