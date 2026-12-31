import SwiftUI
import FirebaseFirestore

// F10 · Admin — Badge management.
// The Hobby Log (F4) has seven achievement badges that unlock automatically
// (AchievementBadge.swift). Each one someone earns is saved as `userBadges/{uid}_{badgeId}`.
// Here the admin sees how many explorers unlocked each badge, who has it, and can take a badge
// away (isActive = false) or give it back / give it to someone. The Hobby Log never gives a
// badge back by itself once an admin has taken it away.

struct AdminBadgesView: View {
    @State private var counts: [String: Int] = [:]
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                Text("\(AchievementBadge.allCases.count) badges · they unlock automatically each time an explorer logs an activity.")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)

                VStack(spacing: 0) {
                    ForEach(Array(AchievementBadge.allCases.enumerated()), id: \.element.id) { index, badge in
                        if index > 0 { Divider().overlay(Color.phLine) }
                        NavigationLink {
                            AdminBadgeDetailView(badge: badge)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: badge.systemImage)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(Color.phBrand)
                                    .frame(width: 42, height: 42)
                                    .background(Color.phBrandTint, in: Circle())
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(badge.name).font(.phHeadline).foregroundStyle(Color.phInk)
                                    Text(badge.howToEarn).font(.phFootnote).foregroundStyle(Color.phInk2)
                                }
                                Spacer()
                                Text(counts[badge.id].map { "\($0)" } ?? (loaded ? "0" : "–"))
                                    .font(.phHeadline).foregroundStyle(Color.phInk2)
                                    .accessibilityLabel("\(counts[badge.id] ?? 0) explorers")
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(Color.phInk3)
                            }
                            .padding(PHSpacing.m)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .phCard(padding: 0)

                Label("The numbers show how many explorers have each badge right now.", systemImage: "info.circle")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    /// One cheap count per badge.
    private func load() async {
        for badge in AchievementBadge.allCases {
            counts[badge.id] = try? await AdminService.count(
                AdminService.db.collection(FirestoreCollections.userBadges)
                    .whereField("badgeId", isEqualTo: badge.id)
                    .whereField("isActive", isEqualTo: true))
        }
        loaded = true
    }
}

// MARK: - One badge: who has it

private struct AdminBadgeHolder: Identifiable, Hashable {
    let id: String          // userBadges document id
    let userId: String
    var name: String
    var isActive: Bool
    let awardedAt: Date?
    let awardedBy: String
}

struct AdminBadgeDetailView: View {
    @Environment(SessionStore.self) private var session
    let badge: AchievementBadge

    @State private var holders: [AdminBadgeHolder] = []
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var revoking: AdminBadgeHolder?
    @State private var showAward = false

    private var active: [AdminBadgeHolder] { holders.filter(\.isActive) }
    private var revoked: [AdminBadgeHolder] { holders.filter { !$0.isActive } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                HStack(spacing: 14) {
                    Image(systemName: badge.systemImage)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.phBrand, in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(badge.name).font(.phTitle2).foregroundStyle(Color.phInk)
                        Text("Unlocked by \(active.count) explorer\(active.count == 1 ? "" : "s")")
                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text("RULE").phOverline()
                    Text(badge.howToEarn).font(.phBody).foregroundStyle(Color.phInk)
                    Text("Checked automatically by the Hobby Log.").font(.phFootnote).foregroundStyle(Color.phInk2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .phCard()

                PHButton("Give this badge to someone", kind: .secondary, systemImage: "plus") { showAward = true }

                if let errorMessage {
                    AdminLoadError(message: errorMessage) { Task { await load() } }
                }

                Text("HAS THIS BADGE").phOverline()
                if isLoading && !loaded {
                    ProgressView().frame(maxWidth: .infinity)
                } else if active.isEmpty {
                    Text("No one yet.").font(.phSubhead).foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity, alignment: .leading).phCard()
                } else {
                    holderList(active)
                }

                if !revoked.isEmpty {
                    Text("TAKEN AWAY").phOverline()
                    holderList(revoked)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle(badge.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await load() } }
        .refreshable { await load() }
        .sheet(item: $revoking) { holder in
            AdminReasonSheet(title: "Take badge away",
                             message: "\(holder.name) loses “\(badge.name)”. The Hobby Log won't give it back by itself.",
                             actionTitle: "Take away",
                             placeholder: "e.g. Entries were made up") { reason in
                try await setActive(false, userId: holder.userId, name: holder.name, reason: reason)
            }
        }
        .sheet(isPresented: $showAward) {
            AdminPickUserSheet(title: "Give “\(badge.name)”",
                               excluded: Set(active.map(\.userId))) { userId, name in
                try await setActive(true, userId: userId, name: name, reason: "")
            }
        }
    }

    private func holderList(_ list: [AdminBadgeHolder]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(list.enumerated()), id: \.element.id) { index, holder in
                if index > 0 { Divider().overlay(Color.phLine) }
                HStack(spacing: 12) {
                    ChatAvatar(name: holder.name, seed: holder.userId, size: 36)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(holder.name).font(.phHeadline).foregroundStyle(Color.phInk)
                        Text([holder.awardedBy == "hobbyLog" ? "Earned" : "Given by an admin",
                              holder.awardedAt?.formatted(.dateTime.day().month(.abbreviated).year())]
                                .compactMap { $0 }.joined(separator: " · "))
                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                    }
                    Spacer()
                    if holder.isActive {
                        Button("Take away", role: .destructive) { revoking = holder }
                            .font(.phSubhead.weight(.semibold))
                    } else {
                        Button("Give back") {
                            Task {
                                do { try await setActive(true, userId: holder.userId, name: holder.name, reason: "") }
                                catch { errorMessage = error.localizedDescription }
                            }
                        }
                        .font(.phSubhead.weight(.semibold))
                    }
                }
                .padding(PHSpacing.m)
            }
        }
        .phCard(padding: 0)
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            let db = AdminService.db
            let snapshot = try await db.collection(FirestoreCollections.userBadges)
                .whereField("badgeId", isEqualTo: badge.id).getDocuments()
            var list = snapshot.documents.map { document -> AdminBadgeHolder in
                let data = document.data()
                return AdminBadgeHolder(id: document.documentID, userId: data.adminString("userId"),
                                        name: "PearlHunt member", isActive: data["isActive"] as? Bool ?? false,
                                        awardedAt: data.adminDate("awardedAt"), awardedBy: data.adminString("awardedBy"))
            }
            // Names, 30 people per read.
            let ids = Array(Set(list.map(\.userId).filter { !$0.isEmpty }))
            var names: [String: String] = [:]
            for start in stride(from: 0, to: ids.count, by: 30) {
                let chunk = Array(ids[start..<min(start + 30, ids.count)])
                let users = try await db.collection(FirestoreCollections.users)
                    .whereField(FieldPath.documentID(), in: chunk).getDocuments()
                for user in users.documents { names[user.documentID] = user.data().adminString("fullName") }
            }
            for i in list.indices {
                if let name = names[list[i].userId], !name.isEmpty { list[i].name = name }
            }
            holders = list.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load who has this badge. \(error.localizedDescription)"
        }
    }

    private func setActive(_ isActive: Bool, userId: String, name: String, reason: String) async throws {
        let admin = try AdminService.requireAdmin(session)
        let db = AdminService.db
        let batch = db.batch()
        let ref = db.collection(FirestoreCollections.userBadges).document("\(userId)_\(badge.id)")
        if holders.contains(where: { $0.userId == userId }) {
            batch.updateData(["isActive": isActive, "updatedAt": Timestamp(date: .now), "updatedBy": admin.id], forDocument: ref)
        } else {
            batch.setData(["userId": userId, "badgeId": badge.id, "isActive": true,
                           "awardedBy": admin.id, "awardedAt": Timestamp(date: .now)], forDocument: ref)
        }
        AdminService.audit(batch, adminId: admin.id, adminName: admin.name,
                           action: isActive ? .badgeAwarded : .badgeRevoked,
                           targetId: userId, targetName: "\(name) (\(badge.name))", reason: reason)
        try await batch.commit()
        await AdminService.notify(userId, kind: .badge,
                                  title: isActive ? "You got the “\(badge.name)” badge" : "The “\(badge.name)” badge was removed",
                                  body: isActive ? "Given by the PearlHunt team." : reason)
        await load()
    }
}

/// Pick a person (used to give a badge).
struct AdminPickUserSheet: View {
    @Environment(\.dismiss) private var dismiss
    let title: String
    var excluded: Set<String> = []
    let onPick: (String, String) async throws -> Void

    @State private var users: [AdminUserRow] = []
    @State private var search = ""
    @State private var isSaving = false
    @State private var errorMessage: String?

    private var shown: [AdminUserRow] {
        users.filter { user in
            !excluded.contains(user.id) && user.role != .admin &&
            (search.isEmpty || user.name.localizedCaseInsensitiveContains(search)
             || user.email.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        NavigationStack {
            List {
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(Color.phBrand)
                }
                ForEach(shown) { user in
                    Button {
                        pick(user)
                    } label: {
                        HStack(spacing: 12) {
                            ChatAvatar(name: user.name, seed: user.id, photoURL: user.photoURL, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(user.name).foregroundStyle(Color.phInk)
                                Text(user.role.displayName).font(.phFootnote).foregroundStyle(Color.phInk2)
                            }
                        }
                    }
                    .disabled(isSaving)
                }
            }
            .searchable(text: $search, prompt: "Search people")
            .overlay { if users.isEmpty { ProgressView() } }
            .scrollContentBackground(.hidden)
            .background(Color("AppBackground").ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .task {
                let snapshot = try? await AdminService.db.collection(FirestoreCollections.users).getDocuments()
                users = (snapshot?.documents ?? [])
                    .map { AdminUserRow(id: $0.documentID, data: $0.data()) }
                    .sorted { $0.name < $1.name }
            }
        }
        .tint(.phBrand)
    }

    private func pick(_ user: AdminUserRow) {
        isSaving = true
        Task {
            do {
                try await onPick(user.id, user.name)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isSaving = false
        }
    }
}
