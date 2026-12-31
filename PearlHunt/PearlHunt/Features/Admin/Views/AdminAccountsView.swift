import SwiftUI
import FirebaseFirestore

// F9 · Admin — Account approvals.
// New Activity Providers sign up with their business name, CR number and a CR document (F5).
// They wait on ProviderPendingView until an admin approves or rejects them here; that screen
// listens to `users/{uid}.providerStatus` and moves on by itself.

struct AdminApplication: Identifiable, Hashable {
    let id: String
    let name: String
    let email: String
    let businessName: String
    let crNumber: String
    let documentURL: String
    let submittedAt: Date?
    let joinedAt: Date?

    init(id: String, data: [String: Any]) {
        self.id = id
        name = data.adminString("fullName")
        email = data.adminString("email")
        businessName = data.adminString("businessName")
        crNumber = data.adminString("crNumber")
        documentURL = data.adminString("documentURL")
        submittedAt = data.adminDate("applicationSubmittedAt")
        joinedAt = data.adminDate("createdAt")
    }

    var title: String { businessName.isEmpty ? name : businessName }
}

struct AdminAccountApprovalsView: View {
    @State private var applications: [AdminApplication] = []
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text("Activity providers can't publish listings until their business is approved.")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)

                if let errorMessage {
                    AdminLoadError(message: errorMessage) { Task { await load() } }
                } else if isLoading && !loaded {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                } else if applications.isEmpty {
                    ContentUnavailableView("No pending accounts", systemImage: "person.crop.circle.badge.checkmark",
                                           description: Text("New provider sign-ups appear here."))
                        .padding(.top, PHSpacing.xl)
                } else {
                    VStack(spacing: 0) {
                        ForEach(Array(applications.enumerated()), id: \.element.id) { index, application in
                            if index > 0 { Divider().overlay(Color.phLine) }
                            NavigationLink {
                                AdminApplicationDetailView(application: application) { done in
                                    applications.removeAll { $0.id == done }
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    ChatAvatar(name: application.title, seed: application.id, size: 42)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(application.title).font(.phHeadline).foregroundStyle(Color.phInk)
                                        Text("Activity provider · sent \((application.submittedAt ?? application.joinedAt ?? .now).adminRelative)")
                                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                                    }
                                    Spacer()
                                    AdminPill(text: "Pending", tone: .warning)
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
        .navigationTitle("Account approvals")
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let snapshot = try await AdminService.db.collection(FirestoreCollections.users)
                .whereField("providerStatus", isEqualTo: ProviderStatus.pending.rawValue)
                .getDocuments()
            applications = snapshot.documents
                .map { AdminApplication(id: $0.documentID, data: $0.data()) }
                .sorted { ($0.submittedAt ?? .distantPast) < ($1.submittedAt ?? .distantPast) }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load applications. \(error.localizedDescription)"
        }
    }
}

struct AdminApplicationDetailView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    let application: AdminApplication
    var onDecided: (String) -> Void = { _ in }

    @State private var showReject = false
    @State private var showDocument = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                VStack(spacing: 0) {
                    AdminDetailRow(label: "Type", value: "Activity provider")
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Business", value: application.businessName)
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Contact", value: application.name)
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Email", value: application.email)
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "CR number", value: application.crNumber)
                    if let submitted = application.submittedAt {
                        Divider().overlay(Color.phLine)
                        AdminDetailRow(label: "Sent", value: submitted.formatted(date: .abbreviated, time: .shortened))
                    }
                }
                .phCard(padding: 0)

                Text("Documents").font(.phTitle2).foregroundStyle(Color.phInk)
                Group {
                    if application.documentURL.isEmpty {
                        Label("No document was uploaded.", systemImage: "doc.badge.ellipsis")
                            .font(.phSubhead).foregroundStyle(Color.phInk2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(PHSpacing.m)
                    } else {
                        Button { showDocument = true } label: {
                            AdminMenuRow(title: "Commercial registration", systemImage: "doc.text")
                        }
                        .buttonStyle(.plain)
                    }
                }
                .phCard(padding: 0)

                Label("Check that the CR number matches the document and the business name.", systemImage: "info.circle")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(application.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) { AdminPill(text: "Pending", tone: .warning) }
        }
        .safeAreaInset(edge: .bottom) {
            VStack(spacing: 10) {
                PHButton("Approve account", isLoading: isSaving) { Task { await approve() } }
                PHButton("Reject with reason", kind: .secondary) { showReject = true }
            }
            .disabled(isSaving)
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.s)
            .background(Color.phBackground)
        }
        .sheet(isPresented: $showReject) {
            AdminReasonSheet(title: "Reject account",
                             message: "\(application.title) will see this reason and can fix their details and send them again.",
                             actionTitle: "Reject",
                             placeholder: "e.g. The CR number doesn't match the document") { reason in
                try await decide(approved: false, reason: reason)
            }
        }
        .fullScreenCover(isPresented: $showDocument) {
            AdminDocumentViewer(title: "Commercial registration", url: application.documentURL)
        }
    }

    private func approve() async {
        isSaving = true
        defer { isSaving = false }
        do {
            try await decide(approved: true, reason: "")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func decide(approved: Bool, reason: String) async throws {
        let admin = try AdminService.requireAdmin(session)
        let batch = AdminService.db.batch()
        var fields: [String: Any] = [
            "providerStatus": approved ? ProviderStatus.approved.rawValue : ProviderStatus.rejected.rawValue
        ]
        fields["adminNote"] = approved ? FieldValue.delete() : reason
        batch.updateData(fields, forDocument: AdminService.db.collection(FirestoreCollections.users).document(application.id))
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name,
                           action: approved ? .accountApproved : .accountRejected,
                           targetId: application.id, targetName: application.title, reason: reason)
        try await batch.commit()
        await AdminService.notify(application.id, kind: .account,
                                  title: approved ? "Your business is approved" : "Your application needs changes",
                                  body: approved ? "You can now create listings on PearlHunt." : reason)
        onDecided(application.id)
        dismiss()
    }
}

/// Full-screen view of an uploaded document photo, with pinch to zoom.
struct AdminDocumentViewer: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    let url: String
    @State private var scale: CGFloat = 1

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()
                if let link = URL(string: url) {
                    AsyncImage(url: link) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFit()
                                .scaleEffect(scale)
                                .gesture(MagnifyGesture().onChanged { scale = max(1, min($0.magnification, 4)) })
                                .onTapGesture(count: 2) { withAnimation { scale = scale > 1 ? 1 : 2 } }
                        case .failure:
                            Label("Couldn't open the document.", systemImage: "doc.badge.ellipsis").foregroundStyle(.white)
                        default:
                            ProgressView().tint(.white)
                        }
                    }
                    .accessibilityLabel(title)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}
