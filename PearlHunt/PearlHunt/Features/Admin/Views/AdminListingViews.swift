import SwiftUI
import FirebaseFirestore

// F9 · Admin — Listings tab: pending listings from providers (F2), oldest first.
// Approve, or reject with a reason and the things to fix. The provider's dashboard
// (ProviderStore) picks up the new status, `adminNote` and `fixItems` by itself.

struct AdminListingsView: View {
    var body: some View {
        NavigationStack {
            AdminPendingListingsList()
        }
        .tint(.phBrand)
    }
}

/// The list of pending listings. Also opened from the Dashboard.
struct AdminPendingListingsList: View {
    @State private var listings: [Listing] = []
    @State private var category = "All"
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var loaded = false

    private var shown: [Listing] {
        listings.filter { category == "All" || $0.category == category }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                HStack {
                    Text("Oldest first").font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk2)
                    Spacer()
                    Menu {
                        Picker("Category", selection: $category) {
                            Text("All categories").tag("All")
                            ForEach(ActivityCategory.allCases) { Text($0.rawValue).tag($0.rawValue) }
                        }
                    } label: {
                        Label(category == "All" ? "All categories" : category, systemImage: "line.3.horizontal.decrease.circle")
                            .font(.phSubhead.weight(.semibold))
                    }
                }

                if let errorMessage {
                    AdminLoadError(message: errorMessage) { Task { await load() } }
                } else if isLoading && !loaded {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                } else if shown.isEmpty {
                    ContentUnavailableView("No pending listings", systemImage: "checkmark.seal",
                                           description: Text("New listings from providers appear here."))
                        .padding(.top, PHSpacing.xl)
                }

                VStack(spacing: 0) {
                    ForEach(Array(shown.enumerated()), id: \.element.id) { index, listing in
                        if index > 0 { Divider().overlay(Color.phLine) }
                        NavigationLink {
                            AdminListingReviewView(listing: listing) { removed in
                                listings.removeAll { $0.id == removed }
                            }
                        } label: {
                            row(listing)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .phCard(padding: 0)
                .opacity(shown.isEmpty ? 0 : 1)
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Pending listings")
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    private func row(_ listing: Listing) -> some View {
        HStack(spacing: 12) {
            AdminIcon(systemImage: ActivityCategory.from(listing.category).symbol)
            VStack(alignment: .leading, spacing: 3) {
                Text(listing.title).font(.phHeadline).foregroundStyle(Color.phInk)
                Text("\(listing.providerName) · waiting \(listing.submittedAt.adminRelative.replacingOccurrences(of: " ago", with: ""))")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
            }
            Spacer()
            AdminPill(text: "Pending", tone: .warning)
        }
        .padding(PHSpacing.m)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the listing to approve or reject")
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let snapshot = try await AdminService.db.collection(FirestoreCollections.listings)
                .whereField("status", isEqualTo: ListingStatus.pending.rawValue)
                .getDocuments()
            listings = snapshot.documents.compactMap { try? $0.data(as: Listing.self) }
                .sorted { $0.submittedAt < $1.submittedAt }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load listings. \(error.localizedDescription)"
        }
    }
}

// MARK: - Review one listing

struct AdminListingReviewView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    let listing: Listing
    var onDecided: (String) -> Void = { _ in }

    @State private var sessions: [Date] = []
    @State private var showReject = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                AdminRemoteImage(url: listing.photoURLs.first, height: 190,
                                 placeholderSymbol: ActivityCategory.from(listing.category).symbol)

                VStack(alignment: .leading, spacing: 6) {
                    Text(listing.title).font(.phTitle1).foregroundStyle(Color.phInk)
                    Label("\(listing.providerName) · sent \(listing.submittedAt.formatted(.dateTime.day().month(.abbreviated)))",
                          systemImage: "person")
                        .font(.phFootnote).foregroundStyle(Color.phInk2)
                }

                VStack(spacing: 0) {
                    AdminDetailRow(label: "Category", value: listing.category)
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Price", value: "\(listing.priceText) per person")
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Group size", value: "Up to \(listing.maxGroupSize)")
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Location", value: listing.locationName)
                    Divider().overlay(Color.phLine)
                    AdminDetailRow(label: "Dates", value: datesText)
                    if let difficulty = listing.difficulty {
                        Divider().overlay(Color.phLine)
                        AdminDetailRow(label: "Level", value: difficulty)
                    }
                }
                .phCard(padding: 0)

                Text(listing.description).font(.phBody).foregroundStyle(Color.phInk)

                if listing.photoURLs.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(listing.photoURLs.dropFirst(), id: \.self) { url in
                                AdminRemoteImage(url: url, height: 90).frame(width: 120)
                            }
                        }
                    }
                }

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Review listing")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                PHButton("Reject", kind: .secondary) { showReject = true }
                PHButton("Approve", isLoading: isSaving) { Task { await approve() } }
            }
            .disabled(isSaving)
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.s)
            .background(Color.phBackground)
        }
        .sheet(isPresented: $showReject) {
            AdminRejectListingSheet(listing: listing) { reason, fixItems in
                try await reject(reason: reason, fixItems: fixItems)
            }
        }
        .task { await loadSessions() }
    }

    private var datesText: String {
        guard !sessions.isEmpty else { return "No sessions yet" }
        let shown = sessions.prefix(3).map { $0.formatted(.dateTime.day().month(.abbreviated)) }
        return shown.joined(separator: ", ") + (sessions.count > 3 ? " +\(sessions.count - 3)" : "")
    }

    /// Upcoming sessions the provider added (F2 `timeSlots`).
    private func loadSessions() async {
        guard let id = listing.id else { return }
        let snapshot = try? await AdminService.db.collection(FirestoreCollections.timeSlots)
            .whereField("activityId", isEqualTo: id)
            .getDocuments()
        sessions = (snapshot?.documents ?? [])
            .compactMap { $0.data().adminDate("startDate") }
            .filter { $0 > .now }
            .sorted()
    }

    private func approve() async {
        guard let id = listing.id else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let admin = try AdminService.requireAdmin(session)
            let batch = AdminService.db.batch()
            batch.updateData([
                "status": ListingStatus.approved.rawValue,
                "adminNote": FieldValue.delete(),
                "fixItems": FieldValue.delete(),
                "reviewedAt": Timestamp(date: .now)
            ], forDocument: AdminService.db.collection(FirestoreCollections.listings).document(id))
            AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: .listingApproved,
                               targetId: id, targetName: listing.title)
            try await batch.commit()
            await AdminService.notify(listing.providerId, kind: .general,
                                      title: "“\(listing.title)” is live",
                                      body: "Your listing was approved and explorers can now book it.")
            onDecided(id)
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func reject(reason: String, fixItems: [ListingFixItem]) async throws {
        guard let id = listing.id else { return }
        let admin = try AdminService.requireAdmin(session)
        let batch = AdminService.db.batch()
        let items = try fixItems.map { try Firestore.Encoder().encode($0) }
        batch.updateData([
            "status": ListingStatus.rejected.rawValue,
            "adminNote": reason,
            "fixItems": items,
            "reviewedAt": Timestamp(date: .now)
        ], forDocument: AdminService.db.collection(FirestoreCollections.listings).document(id))
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name, action: .listingRejected,
                           targetId: id, targetName: listing.title, reason: reason)
        try await batch.commit()
        await AdminService.notify(listing.providerId, kind: .general,
                                  title: "“\(listing.title)” needs changes",
                                  body: reason)
        onDecided(id)
        dismiss()
    }
}

// MARK: - Reject with a reason and what to fix

struct AdminRejectListingSheet: View {
    @Environment(\.dismiss) private var dismiss
    let listing: Listing
    let onReject: (String, [ListingFixItem]) async throws -> Void

    @State private var reason = ""
    @State private var fixSafety = false
    @State private var fixPhotos = false
    @State private var fixDetails = false
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var trimmed: String { reason.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(listing.title).font(.phHeadline)
                }
                Section("Reason (required)") {
                    TextField("e.g. Please add safety information for children", text: $reason, axis: .vertical)
                        .lineLimit(3...6)
                }
                Section {
                    Toggle("Safety information", isOn: $fixSafety)
                    Toggle("Photos", isOn: $fixPhotos)
                    Toggle("Price, dates or details", isOn: $fixDetails)
                } header: {
                    Text("Ask the provider to fix")
                } footer: {
                    Text("These show as a checklist on the provider's listing, so they know exactly what to change before sending it again.")
                }
                .tint(.phBrand)
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(Color.phBrand)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle("Reject listing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() }.disabled(isSaving) }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reject", role: .destructive) { save() }
                        .disabled(trimmed.isEmpty || isSaving)
                }
            }
            .interactiveDismissDisabled(isSaving)
        }
        .tint(.phBrand)
    }

    private func save() {
        var items: [ListingFixItem] = []
        if fixSafety {
            items.append(ListingFixItem(title: "Add safety information", detail: "Asked by the PearlHunt team", kind: .safety, isDone: false))
        }
        if fixPhotos {
            items.append(ListingFixItem(title: "Update the photos", detail: "Clear, well lit photos of the activity", kind: .photo, isDone: false))
        }
        if fixDetails {
            items.append(ListingFixItem(title: "Check price, dates and details", detail: "See the admin's note", kind: .details, isDone: false))
        }
        isSaving = true
        errorMessage = nil
        Task {
            do {
                try await onReject(trimmed, items)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isSaving = false
        }
    }
}
