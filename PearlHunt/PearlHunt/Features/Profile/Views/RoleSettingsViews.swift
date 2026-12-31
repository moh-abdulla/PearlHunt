import SwiftUI
import FirebaseFirestore

// F5 · Profile Settings — Hadi Abbas
// Settings that only one kind of account has. SettingsMainView shows the right section:
//  • Activity Provider → Business: business details, verification status and the CR document.
//  • Community Host    → Community: community profile (shown on their events) and event defaults.
//  • Admin             → Admin: moderation defaults, your admin activity, what admins can do.
// Explorers keep the settings they already have.

/// Shared keys for settings kept on this device (no Firebase reads or writes).
nonisolated enum RoleSettingsKeys {
    static let hostDefaultCapacity = "host.defaultCapacity"
    static let hostDefaultDuration = "host.defaultDurationMinutes"
    static let adminDefaultSuspension = "admin.defaultSuspension"
}

// MARK: - Provider · Business details & verification

struct ProviderBusinessSettingsView: View {
    @Environment(SessionStore.self) private var session
    @State private var showDocument = false

    private var user: AppUser? { session.currentUser }

    private var statusText: String {
        switch user?.providerStatus {
        case .approved: "Verified provider"
        case .rejected: "Needs changes"
        default: "Waiting for approval"
        }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    Image(systemName: user?.providerStatus == .approved ? "checkmark.seal.fill" : "clock.badge.exclamationmark")
                        .font(.title2)
                        .foregroundStyle(user?.providerStatus == .approved ? Color.phSuccess : Color.phWarning)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(statusText).font(.phHeadline)
                        Text(user?.providerStatus == .approved
                             ? "Explorers see a Verified provider tag on your listings."
                             : "An admin checks your business before you can publish listings.")
                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                    }
                }
                .padding(.vertical, 4)
                .accessibilityElement(children: .combine)
            }

            Section("Business") {
                LabeledContent("Business name", value: user?.businessName ?? "—")
                LabeledContent("CR number", value: user?.crNumber ?? "—")
                if let sent = user?.applicationSubmittedAt {
                    LabeledContent("Sent for checking", value: sent.formatted(date: .abbreviated, time: .omitted))
                }
            }

            Section {
                if let url = user?.documentURL, !url.isEmpty {
                    Button {
                        showDocument = true
                    } label: {
                        Label("Commercial registration", systemImage: "doc.text")
                    }
                } else {
                    Label("No document uploaded", systemImage: "doc.badge.ellipsis")
                        .foregroundStyle(Color.phInk2)
                }
            } header: {
                Text("Document")
            } footer: {
                Text("In the app, only you and PearlHunt admins can see this document. To change your business details or document, contact support@pearlhunt.bh, because changes need to be checked again.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .tint(Color.phBrand)
        .navigationTitle("Business")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $showDocument) {
            AdminDocumentViewer(title: "Commercial registration", url: user?.documentURL ?? "")
        }
    }
}

// MARK: - Host · Community profile & event defaults

struct HostCommunitySettingsView: View {
    @Environment(SessionStore.self) private var session
    @AppStorage(RoleSettingsKeys.hostDefaultCapacity) private var defaultCapacity = 20
    @AppStorage(RoleSettingsKeys.hostDefaultDuration) private var defaultDuration = 120

    @State private var communityName = ""
    @State private var communityAbout = ""
    @State private var loaded = false
    @State private var isSaving = false
    @State private var savedMessage: String?
    @State private var errorMessage: String?

    private let durations = [30, 60, 90, 120, 150, 180, 240, 300, 360]

    private var hasChanges: Bool {
        communityName.trimmingCharacters(in: .whitespaces) != (session.currentUser?.communityName ?? "")
            || communityAbout.trimmingCharacters(in: .whitespacesAndNewlines) != (session.currentUser?.communityAbout ?? "")
    }

    var body: some View {
        Form {
            Section {
                TextField("e.g. Seef Green Volunteers", text: $communityName)
                    .textInputAutocapitalization(.words)
                TextField("What your community does", text: $communityAbout, axis: .vertical)
                    .lineLimit(2...5)
            } header: {
                Text("Community profile")
            } footer: {
                Text("Shown under your name on the events you create, so people know who's organising.")
            }

            Section {
                Stepper(value: $defaultCapacity, in: 2...500, step: 5) {
                    LabeledContent("Capacity", value: "\(defaultCapacity) people")
                }
                Picker("Length", selection: $defaultDuration) {
                    ForEach(durations, id: \.self) { Text(durationText($0)).tag($0) }
                }
            } header: {
                Text("New event defaults")
            } footer: {
                Text("“Create community event” starts with these. You can still change them for each event. Saved on this phone.")
            }

            if let errorMessage {
                Text(errorMessage).foregroundStyle(Color.phBrand)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .tint(Color.phBrand)
        .navigationTitle("Community")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isSaving ? "Saving…" : "Save") { save() }
                    .disabled(!hasChanges || isSaving)
            }
        }
        .overlay(alignment: .bottom) {
            if let savedMessage {
                Label(savedMessage, systemImage: "checkmark.circle.fill")
                    .font(.phSubhead.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onAppear {
            guard !loaded else { return }
            communityName = session.currentUser?.communityName ?? ""
            communityAbout = session.currentUser?.communityAbout ?? ""
            loaded = true
        }
    }

    private func durationText(_ minutes: Int) -> String {
        let hours = minutes / 60, rest = minutes % 60
        switch (hours, rest) {
        case (0, _): return "\(rest) min"
        case (_, 0): return "\(hours) hour\(hours == 1 ? "" : "s")"
        default: return "\(hours) h \(rest) min"
        }
    }

    private func save() {
        guard let uid = session.currentUser?.id else { return }
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await Firestore.firestore().collection(FirestoreCollections.users).document(uid).updateData([
                    "communityName": communityName.trimmingCharacters(in: .whitespaces),
                    "communityAbout": communityAbout.trimmingCharacters(in: .whitespacesAndNewlines)
                ])
                await session.refreshUser()
                withAnimation { savedMessage = "Community profile saved" }
                try? await Task.sleep(for: .seconds(2))
                withAnimation { savedMessage = nil }
            } catch {
                errorMessage = "Couldn't save. \(error.localizedDescription)"
            }
            isSaving = false
        }
    }
}

// MARK: - Admin · Moderation defaults & activity

struct AdminSettingsView: View {
    @Environment(SessionStore.self) private var session
    @AppStorage(RoleSettingsKeys.adminDefaultSuspension) private var defaultSuspension = "7 days"
    @State private var myActions: Int?
    @State private var allActions: Int?

    private let lengths = ["24 hours", "7 days", "30 days", "Permanent"]

    var body: some View {
        Form {
            Section {
                LabeledContent("Decisions you made", value: myActions.map(String.init) ?? "–")
                LabeledContent("All admin decisions", value: allActions.map(String.init) ?? "–")
            } header: {
                Text("Your admin activity")
            } footer: {
                Text("From the audit log. Every approval, rejection, warning, suspension and removal is saved there.")
            }

            Section {
                Picker("Suspension length", selection: $defaultSuspension) {
                    ForEach(lengths, id: \.self) { Text($0).tag($0) }
                }
            } header: {
                Text("Moderation defaults")
            } footer: {
                Text("“Suspend account” starts with this length. You can still pick another one each time. Saved on this phone.")
            }

            Section("What admins can do") {
                Label("Approve or reject listings and provider accounts", systemImage: "checkmark.seal")
                Label("Verify community events", systemImage: "calendar.badge.checkmark")
                Label("Handle reports on listings, reviews, posts and messages", systemImage: "flag")
                Label("Warn, suspend and reinstate accounts", systemImage: "hand.raised")
                Label("Give or take away badges", systemImage: "rosette")
            }
            .font(.phSubhead)
            .foregroundStyle(Color.phInk)
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .tint(Color.phBrand)
        .navigationTitle("Admin")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadCounts() }
    }

    /// Two cheap counts (1 read each per 1,000 log entries).
    private func loadCounts() async {
        let logs = Firestore.firestore().collection(AdminCollections.auditLogs)
        allActions = try? await logs.count.getAggregation(source: .server).count.intValue
        if let uid = session.currentUser?.id {
            myActions = try? await logs.whereField("actorId", isEqualTo: uid)
                .count.getAggregation(source: .server).count.intValue
        }
    }
}
