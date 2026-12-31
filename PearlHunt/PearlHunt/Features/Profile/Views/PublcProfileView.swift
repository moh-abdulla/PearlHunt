import SwiftUI
import FirebaseFirestore

/// Someone else's profile — a full page with the same design as your own Profile tab:
/// photo, name, "1 experience • 1 badge • 1 friend", then "Hobby Log | Friends".
/// - Hobby Log: Experiences / Categories / Week streak, Badges (x of 7), and their entries by month.
/// - Friends: their friends — tap one to see that person's profile.
///
/// Opened full screen from "View profile" on the profile sheet in Messaging.
/// Uses F4's Hobby Log (Mohamed) and F8's friendships (Ali Khamis).
/// Privacy: only entries set to "Everyone" — plus "Friends only" ones if you're friends. Never "Only me".
struct PublicProfileView: View {
    @Environment(\.dismiss) private var dismiss
    let userId: String
    let fallbackName: String

    var body: some View {
        NavigationStack {
            PublicProfileContent(userId: userId, fallbackName: fallbackName)
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").fontWeight(.semibold)
                        }
                        .accessibilityLabel("Back")
                    }
                }
        }
        .tint(Color.phBrand)
    }
}

/// The profile itself (also pushed when you tap one of their friends).
struct PublicProfileContent: View {
    enum Section: String, CaseIterable {
        case hobbyLog = "Hobby Log"
        case friends = "Friends"
    }

    /// One of their friends.
    struct Friend: Identifiable, Hashable {
        let id: String
        let name: String
    }

    @Environment(SessionStore.self) private var session

    let userId: String
    let fallbackName: String

    @State private var section: Section = .hobbyLog
    @State private var user: AppUser?
    @State private var entries: [HobbyEntry] = []
    @State private var earnedBadgeIds: Set<String> = []
    @State private var friends: [Friend] = []
    @State private var friendsArePrivate = false
    /// They turned on "Hide my friends list" (Settings → Privacy & visibility).
    @State private var friendsHidden = false
    @State private var isFriend = false
    /// Your friendship with them (F8), so "Remove friend" can delete it.
    @State private var friendship: F8Friendship?
    @State private var showRemoveConfirm = false
    @State private var isLoading = true
    @State private var openEntry: HobbyEntry?
    @State private var showReport = false
    @State private var showBlockConfirm = false
    @State private var toast: String?

    private var myId: String { session.currentUser?.id ?? "" }
    private var isMe: Bool { userId == myId }
    private var name: String { user?.fullName ?? fallbackName }
    private var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
    private var stats: HobbyStats { HobbyStats(entries: entries) }
    private var isBlocked: Bool { BlockList.shared.isBlocked(userId) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                header

                Picker("Section", selection: $section) {
                    ForEach(Section.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)

                switch section {
                case .hobbyLog: hobbyLogTab
                case .friends: friendsTab
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.bottom, PHSpacing.l)
        }
        .phScreenBackground()
        .overlay { if isLoading { ProgressView() } }
        .overlay(alignment: .bottom) {
            if let toast { ProfileToast(text: toast).padding(.bottom, 16) }
        }
        .animation(.easeInOut(duration: 0.25), value: toast)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if !isMe {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if isFriend {
                            Button("Remove friend", systemImage: "person.badge.minus", role: .destructive) {
                                showRemoveConfirm = true
                            }
                        }
                        if isBlocked {
                            Button("Unblock \(firstName)", systemImage: "nosign") { Task { await setBlocked(false) } }
                        } else {
                            Button("Block \(firstName)", systemImage: "nosign", role: .destructive) { showBlockConfirm = true }
                        }
                        Button("Report", systemImage: "flag", role: .destructive) { showReport = true }
                    } label: {
                        Image(systemName: "ellipsis")
                    }
                    .accessibilityLabel("More")
                }
            }
        }
        .navigationDestination(for: Friend.self) { friend in
            PublicProfileContent(userId: friend.id, fallbackName: friend.name)
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $openEntry) { entry in
            PublicEntrySheet(entry: entry)
        }
        .alert("Remove \(firstName) as a friend?", isPresented: $showRemoveConfirm) {
            Button("Remove", role: .destructive) { Task { await removeFriend() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("You'll stop seeing each other's \"Friends only\" posts and entries. You can send a friend request again later.")
        }
        .alert("Block \(name)?", isPresented: $showBlockConfirm) {
            Button("Block", role: .destructive) { Task { await setBlocked(true) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("They won't be able to message you. You can unblock them in Settings → Blocked users.")
        }
        .confirmationDialog("Report \(name)", isPresented: $showReport, titleVisibility: .visible) {
            ForEach(MessageReportReason.allCases.filter { $0 != .other }) { reason in
                Button(reason.rawValue) { Task { await report(reason) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your report is anonymous. Admins will review this profile.")
        }
    }

    // MARK: - Header (same as your own Profile tab)

    private var header: some View {
        HStack(spacing: PHSpacing.m) {
            ChatAvatar(name: name, seed: userId, photoURL: user?.photoURL, size: 72)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: PHSpacing.xs) {
                    Text(name)
                        .font(.phTitle2)
                        .foregroundStyle(Color.phInk)
                        .lineLimit(1)
                        .accessibilityAddTraits(.isHeader)
                    if isFriend {
                        Text("Friends")
                            .font(.phCaption)
                            .foregroundStyle(Color(red: 0.18, green: 0.48, blue: 0.33))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color(red: 0.89, green: 0.95, blue: 0.92),
                                        in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                }
                Text(statsLine)
                    .font(.phFootnote)
                    .foregroundStyle(Color.phInk2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let bio = user?.bio, !bio.isEmpty {
                    Text(bio)
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.top, PHSpacing.xs)
    }

    private var statsLine: String {
        func count(_ n: Int, _ word: String) -> String { "\(n) \(word)\(n == 1 ? "" : "s")" }
        var parts = [count(stats.entryCount, "experience"), count(earnedBadgeIds.count, "badge")]
        if !friendsHidden { parts.append(count(friends.count, "friend")) }
        return parts.joined(separator: " • ")
    }

    // MARK: - Hobby Log tab (same layout as F4's Hobby Log)

    private var hobbyLogTab: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            HStack(spacing: PHSpacing.xs) {
                statBox(stats.entryCount, "Experiences")
                statBox(stats.categoryCount, "Categories")
                statBox(stats.currentWeekStreak, "Week streak")
            }

            VStack(alignment: .leading, spacing: PHSpacing.xs) {
                HStack {
                    Text("Badges").phOverline()
                    Spacer()
                    Text("\(earnedBadgeIds.count) of \(AchievementBadge.allCases.count)")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk2)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: PHSpacing.xs) {
                        ForEach(sortedBadges) { badge in
                            BadgeTile(badge: badge, isEarned: earnedBadgeIds.contains(badge.id))
                        }
                    }
                }
            }

            if entries.isEmpty && !isLoading {
                Text(isMe ? "You haven't logged anything yet." : "\(firstName) hasn't shared any hobby log entries yet.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .padding(.vertical, PHSpacing.s)
            } else {
                ForEach(monthSections, id: \.title) { month in
                    Text(month.title).phOverline()
                        .padding(.top, PHSpacing.xs)
                    ForEach(month.entries) { entry in
                        Button { openEntry = entry } label: { EntryCard(entry: entry) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func statBox(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
                .contentTransition(.numericText())
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, PHSpacing.s)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
        .accessibilityElement(children: .combine)
    }

    /// Earned badges first, then the locked ones.
    private var sortedBadges: [AchievementBadge] {
        AchievementBadge.allCases.sorted { a, b in
            earnedBadgeIds.contains(a.id) && !earnedBadgeIds.contains(b.id)
        }
    }

    /// Entries grouped like the Hobby Log: "DECEMBER 2026", newest first.
    private var monthSections: [(title: String, entries: [HobbyEntry])] {
        let groups = Dictionary(grouping: entries) { entry in
            Calendar.current.dateInterval(of: .month, for: entry.date)?.start ?? entry.date
        }
        return groups.keys.sorted(by: >).map { start in
            (start.formatted(.dateTime.month(.wide).year()), groups[start] ?? [])
        }
    }

    // MARK: - Friends tab

    @ViewBuilder
    private var friendsTab: some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            Text(friendsHidden ? "Friends" : "Friends · \(friends.count)").phOverline()
            if friendsHidden {
                Label("\(firstName) keeps their friends list private.", systemImage: "lock")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .padding(.vertical, PHSpacing.s)
            } else if friendsArePrivate {
                Text("\(firstName)'s friends list isn't available.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .padding(.vertical, PHSpacing.s)
            } else if friends.isEmpty && !isLoading {
                Text(isMe ? "You haven't added any friends yet." : "\(firstName) hasn't added any friends yet.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .padding(.vertical, PHSpacing.s)
            } else {
                ForEach(friends) { friend in
                    NavigationLink(value: friend) {
                        HStack(spacing: PHSpacing.s) {
                            ChatAvatar(name: friend.name, seed: friend.id, size: 44)
                            Text(friend.id == myId ? "\(friend.name) (you)" : friend.name)
                                .font(.phHeadline)
                                .foregroundStyle(Color.phInk)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Color.phInk3)
                        }
                        .padding(PHSpacing.s)
                        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous).strokeBorder(Color.phLine))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(friend.id == myId)
                }
            }
        }
    }

    // MARK: - Loading

    private func load() async {
        defer { isLoading = false }
        if !myId.isEmpty { BlockList.shared.start(uid: myId) }
        user = try? await UserService().fetchUser(uid: userId)

        // Are you friends? (F8) — decides whether "Friends only" entries are shown.
        if !isMe, !myId.isEmpty, let mine = try? await f8LoadFriendships(myId) {
            friendship = mine.first { $0.status == "accepted" && $0.memberIDs.contains(userId) }
            isFriend = friendship != nil
        }

        // Their friends (F8) — unless they hid their friends list (you always see your own).
        if !isMe {
            let privacy = await UserService().preferences(uid: userId, group: "privacy")
            friendsHidden = privacy["hideFriends"] as? Bool ?? false
        }
        if friendsHidden {
            friends = []
        } else {
            do {
                let theirs = try await f8LoadFriendships(userId)
                friends = theirs.filter { $0.status == "accepted" }
                    .map { Friend(id: $0.otherID(for: userId), name: $0.otherName(for: userId)) }
                    .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                friendsArePrivate = false
            } catch {
                friendsArePrivate = true    // the security rules don't allow reading someone else's friends
            }
        }

        entries = await visibleEntries()

        // Badges: read their awards if allowed; otherwise work them out from the entries you can see.
        if let awards = try? await BadgeService().fetchAwards(userId: userId) {
            earnedBadgeIds = awards.active
        } else {
            let stats = HobbyStats(entries: entries)
            earnedBadgeIds = Set(AchievementBadge.allCases.filter { $0.isEarned(stats) }.map(\.id))
        }
    }

    /// Their entries you're allowed to see, newest first.
    private func visibleEntries() async -> [HobbyEntry] {
        if isMe {
            return (try? await HobbyLogService().fetchEntries(userId: userId)) ?? []
        }
        var levels: [EntryVisibility] = [.everyone]
        if isFriend { levels.append(.friends) }

        var result: [HobbyEntry] = []
        // One query per visibility level, so the security rules can check each one.
        for level in levels {
            let snapshot = try? await Firestore.firestore()
                .collection(FirestoreCollections.hobbyEntries)
                .whereField("userId", isEqualTo: userId)
                .whereField("visibility", isEqualTo: level.rawValue)
                .getDocuments()
            result += snapshot?.documents.compactMap { try? $0.data(as: HobbyEntry.self) } ?? []
        }
        return result.sorted { $0.date > $1.date }
    }

    // MARK: - Remove friend / block / report

    /// Removes the friendship (same as F8's "Remove friend").
    private func removeFriend() async {
        guard let friendship else { return }
        do {
            try await F8FriendsService.delete(friendship.id)
            self.friendship = nil
            isFriend = false
            showToast("\(firstName) removed from your friends.")
            await load()      // "Friends only" entries are hidden again
        } catch {
            showToast(error.localizedDescription)
        }
    }

    private func setBlocked(_ blocked: Bool) async {
        do {
            if blocked {
                try await BlockList.shared.block(userId)
                showToast("\(name) is blocked.")
            } else {
                try await BlockList.shared.unblock(userId)
                showToast("\(name) unblocked.")
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    private func report(_ reason: MessageReportReason) async {
        do {
            try await ChatService().reportUser(userId: userId, userName: name, reason: reason,
                                               details: nil, reporterId: myId)
            showToast("Thanks — our team will review this profile.")
        } catch {
            showToast(error.localizedDescription)
        }
    }

    private func showToast(_ text: String) {
        toast = text
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            if toast == text { toast = nil }
        }
    }
}

/// One hobby log entry, opened from someone's profile: photo, title, date, category and notes.
private struct PublicEntrySheet: View {
    let entry: HobbyEntry
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.s) {
                    if let urlString = entry.photoURL, let url = URL(string: urlString) {
                        AsyncImage(url: url) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            Color.phSand
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
                    } else {
                        CategoryThumbnail(category: entry.category, size: 88)
                    }
                    Text(entry.title)
                        .font(.phTitle2)
                        .foregroundStyle(Color.phInk)
                    Label(entry.dateText, systemImage: "calendar")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                    Label(entry.category, systemImage: "tag")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                    if !entry.notes.isEmpty {
                        Text(entry.notes)
                            .font(.phBody)
                            .foregroundStyle(Color.phInk)
                            .padding(.top, PHSpacing.xs)
                    }
                }
                .padding(PHSpacing.l)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .phScreenBackground()
            .navigationTitle("Hobby Log entry")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

#Preview {
    PublicProfileView(userId: "demo", fallbackName: "Layla K.")
        .environment(SessionStore())
}
