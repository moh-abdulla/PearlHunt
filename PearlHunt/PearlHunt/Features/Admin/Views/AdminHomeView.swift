import SwiftUI
import FirebaseFirestore

/// F9 · Admin Approval & Moderation — Ali Mohsin
struct AdminHomeView: View {
    @Environment(SessionStore.self) private var session

    @State private var pendingEvents: [SimpleEvent] = []
    @State private var logs: [SimpleAuditLog] = []
    @State private var selectedSection = 0 // 0 = Pending Queue, 1 = Audit Logs
    @State private var isLoading = false
    @State private var statusMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Picker("Section", selection: $selectedSection) {
                    Text("Pending Events").tag(0)
                    Text("Audit Logs").tag(1)
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal)
                }

                if isLoading {
                    ProgressView("Loading...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if selectedSection == 0 {
                    pendingEventsList
                } else {
                    auditLogsList
                }
            }
            .navigationTitle("Admin Moderation")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await refreshAll() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .task {
                await refreshAll()
            }
        }
    }

    private var pendingEventsList: some View {
        List {
            if pendingEvents.isEmpty {
                ContentUnavailableView(
                    "No Pending Events",
                    systemImage: "checkmark.seal",
                    description: Text("Submitted community events awaiting approval will appear here.")
                )
            } else {
                ForEach(pendingEvents) { event in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(event.title.isEmpty ? "Untitled Event" : event.title)
                            .font(.headline)

                        Text("Organizer: \(event.organizerId)")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let url = URL(string: event.proofImageURL), !event.proofImageURL.isEmpty {
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .empty:
                                    ProgressView()
                                        .frame(height: 160)
                                case .success(let image):
                                    image
                                        .resizable()
                                        .scaledToFit()
                                        .frame(maxHeight: 180)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                case .failure:
                                    Label("Could not load proof image", systemImage: "photo")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                @unknown default:
                                    EmptyView()
                                }
                            }
                        }

                        HStack(spacing: 12) {
                            Button("Verify") {
                                Task { await moderate(event: event, newStatus: "verified", action: "EVENT_VERIFIED") }
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)

                            Button("Reject", role: .destructive) {
                                Task { await moderate(event: event, newStatus: "rejected", action: "EVENT_REJECTED") }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var auditLogsList: some View {
        List {
            if logs.isEmpty {
                ContentUnavailableView(
                    "No Audit Logs Yet",
                    systemImage: "doc.text.magnifyingglass",
                    description: Text("Moderation actions will be recorded here.")
                )
            } else {
                ForEach(logs) { log in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(log.action)
                            .font(.subheadline.bold())
                        Text("Target: \(log.targetId) · Admin: \(log.actorId)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !log.notes.isEmpty {
                            Text(log.notes)
                                .font(.caption)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func refreshAll() async {
        isLoading = true
        defer { isLoading = false }
        do {
            async let loadedEvents = loadPendingEventsFromFirestore()
            async let loadedLogs = loadSimpleAuditLogs()
            pendingEvents = try await loadedEvents
            logs = try await loadedLogs
            statusMessage = nil
        } catch {
            statusMessage = "Failed to load: \(error.localizedDescription)"
        }
    }

    private func moderate(event: SimpleEvent, newStatus: String, action: String) async {
        let adminId = session.currentUser?.id ?? "unknown-admin"
        do {
            let db = Firestore.firestore()
            try await db.collection(FirestoreCollections.events)
                .document(event.id)
                .setData(["verificationStatus": newStatus], merge: true)

            try await writeSimpleAuditLog(
                adminId: adminId,
                action: action,
                targetId: event.id,
                notes: "Event '\(event.title)' marked as \(newStatus)"
            )

            statusMessage = "Marked '\(event.title)' as \(newStatus)."
            await refreshAll()
        } catch {
            statusMessage = "Action failed: \(error.localizedDescription)"
        }
    }
}

#Preview {
    AdminHomeView()
        .environment(SessionStore())
}
