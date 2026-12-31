import SwiftUI
import FirebaseFirestore

// F9 · Admin — Log tab: every admin decision, newest first (`auditLogs`).
// Entries are written in the same batch as the change they describe (AdminService.audit).

struct AdminLogEntry: Identifiable, Hashable {
    let id: String
    let action: AdminAction?
    let rawAction: String
    let actorName: String
    let targetName: String
    let notes: String
    let createdAt: Date?

    init(id: String, data: [String: Any]) {
        self.id = id
        rawAction = data.adminString("action")
        action = AdminAction(rawValue: rawAction)
        actorName = data.adminString("actorName")
        targetName = data.adminString("targetName")
        notes = data.adminString("notes")
        createdAt = data.adminDate("createdAt")
    }

    /// "Approved listing “Freediving Intro”".
    var title: String {
        let label = action?.label ?? rawAction.replacingOccurrences(of: "_", with: " ").capitalized
        return targetName.isEmpty ? label : "\(label) “\(targetName)”"
    }
}

struct AdminAuditLogView: View {
    @State private var entries: [AdminLogEntry] = []
    @State private var search = ""
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var limit = 50

    private var shown: [AdminLogEntry] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return entries }
        return entries.filter {
            $0.title.localizedCaseInsensitiveContains(query) || $0.notes.localizedCaseInsensitiveContains(query)
                || $0.actorName.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: PHSpacing.m) {
                    if let errorMessage {
                        AdminLoadError(message: errorMessage) { Task { await load() } }
                    } else if isLoading && !loaded {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.xl)
                    } else if shown.isEmpty {
                        ContentUnavailableView(search.isEmpty ? "No actions yet" : "No matches",
                                               systemImage: "doc.text.magnifyingglass",
                                               description: Text(search.isEmpty ? "Every admin decision is saved here." : "Try another word."))
                            .padding(.top, PHSpacing.xl)
                    } else {
                        VStack(spacing: 0) {
                            ForEach(Array(shown.enumerated()), id: \.element.id) { index, entry in
                                if index > 0 { Divider().overlay(Color.phLine) }
                                row(entry)
                            }
                        }
                        .phCard(padding: 0)

                        if entries.count >= limit && search.isEmpty {
                            Button("Show older") {
                                limit += 50
                                Task { await load() }
                            }
                            .font(.phSubhead.weight(.semibold))
                            .frame(minHeight: 44)
                        }
                    }
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .navigationTitle("Audit log")
            .searchable(text: $search, prompt: "Search actions")
            .task { if !loaded { await load() } }
            .refreshable { await load() }
        }
        .tint(.phBrand)
    }

    private func row(_ entry: AdminLogEntry) -> some View {
        HStack(alignment: .top, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                if let date = entry.createdAt {
                    Text(date.formatted(.dateTime.day().month(.abbreviated)))
                        .font(.phCaption).foregroundStyle(Color.phInk2)
                    Text(date.formatted(date: .omitted, time: .shortened))
                        .font(.phHeadline).foregroundStyle(Color.phInk)
                } else {
                    Text("Saving…").font(.phCaption).foregroundStyle(Color.phInk2)
                }
            }
            // Sized to its text so "8:35 PM" stays on one line (a fixed width cut off the "M").
            .fixedSize(horizontal: true, vertical: false)
            .frame(minWidth: 90, alignment: .leading)

            VStack(alignment: .leading, spacing: 4) {
                Label(entry.title, systemImage: entry.action?.systemImage ?? "doc.text")
                    .font(.phSubhead.weight(.semibold))
                    .foregroundStyle(Color.phInk)
                    .labelStyle(.titleOnly)
                if !entry.notes.isEmpty {
                    Text("Reason: \(entry.notes)").font(.phFootnote).foregroundStyle(Color.phInk2)
                }
                if !entry.actorName.isEmpty {
                    Text("by \(entry.actorName)").font(.phCaption).foregroundStyle(Color.phInk3)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(PHSpacing.m)
        .accessibilityElement(children: .combine)
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let snapshot = try await AdminService.db.collection(AdminCollections.auditLogs)
                .order(by: "createdAt", descending: true)
                .limit(to: limit)
                .getDocuments()
            entries = snapshot.documents.map { AdminLogEntry(id: $0.documentID, data: $0.data()) }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load the audit log. \(error.localizedDescription)"
        }
    }
}
