import SwiftUI

/// F10 · Community Events & Badges — the host's Events tab.
/// Prototype: HostDashboard_AliMohsin_202301252.
/// Stats, "Create community event", upcoming events, events waiting for the admin, events that
/// need changes, past events, and the host's badges.
struct CommunityEventsHomeView: View {
    @Environment(SessionStore.self) private var session
    @State private var events: [CommunityEvent] = []
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?
    @State private var showCreate = false

    private var upcoming: [CommunityEvent] {
        events.filter(\.isUpcoming).sorted { $0.eventDate < $1.eventDate }
    }
    private var waiting: [CommunityEvent] {
        events.filter { $0.status == .pending }.sorted { $0.eventDate < $1.eventDate }
    }
    private var needsChanges: [CommunityEvent] {
        events.filter { $0.status == .changesRequested || $0.status == .rejected }
            .sorted { $0.createdAt > $1.createdAt }
    }
    private var past: [CommunityEvent] {
        events.filter { $0.status == .verified && $0.isPast }.sorted { $0.eventDate > $1.eventDate }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.l) {
                    header
                    stats

                    PHButton("Create community event", systemImage: "plus") { showCreate = true }

                    if let errorMessage {
                        Label(errorMessage, systemImage: "exclamationmark.triangle")
                            .font(.phFootnote).foregroundStyle(Color.phBrand)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .phCard()
                    }

                    if isLoading && !loaded {
                        ProgressView().frame(maxWidth: .infinity).padding(.top, PHSpacing.l)
                    } else if events.isEmpty {
                        emptyState
                    } else {
                        section("Upcoming", upcoming)
                        section("Waiting for admin", waiting)
                        section("Needs changes", needsChanges)
                        section("Past events", past)
                    }

                    badges
                }
                .padding(PHSpacing.l)
            }
            .phScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .task { if !loaded { await load() } }
            .refreshable { await load() }
            .navigationDestination(isPresented: $showCreate) {
                CreateCommunityEventView(editing: nil) { Task { await load() } }
            }
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack {
            Text("My events").font(.phDisplay).foregroundStyle(Color.phInk)
            Spacer()
            NotificationsBellButton()
                .foregroundStyle(Color.phInk)
                .background(Color.phSurface, in: Circle())
                .overlay(Circle().stroke(Color.phLine))
        }
        .padding(.top, PHSpacing.s)
    }

    private var stats: some View {
        HStack(spacing: PHSpacing.s) {
            statBox("\(upcoming.count)", "Upcoming")
            statBox("\(upcoming.reduce(0) { $0 + $1.going })", "Attendees")
            statBox("\(waiting.count)", "Pending")
        }
    }

    private func statBox(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(loaded ? value : "–").font(.phTitle1).foregroundStyle(Color.phInk)
            Text(label).font(.phFootnote).foregroundStyle(Color.phInk2)
        }
        .frame(maxWidth: .infinity, minHeight: 76)
        .phCard(padding: PHSpacing.s)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func section(_ title: String, _ list: [CommunityEvent]) -> some View {
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: PHSpacing.s) {
                Text(title).font(.phTitle2).foregroundStyle(Color.phInk)
                ForEach(list) { event in
                    NavigationLink {
                        HostEventDetailView(event: event) { Task { await load() } }
                    } label: {
                        CommunityEventRow(event: event, showsStatus: true)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: PHSpacing.s) {
            Image(systemName: "calendar.badge.plus")
                .font(.system(size: 34))
                .foregroundStyle(Color.phBrand)
                .frame(width: 80, height: 80)
                .background(Color.phBrandTint, in: Circle())
            Text("No events yet").font(.phHeadline)
            Text("Create a free community event like a beach clean-up or a meetup. An admin checks it before it appears in the community calendar.")
                .font(.phSubhead).foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, PHSpacing.l)
    }

    private var badges: some View {
        let list = HostBadge.all(for: events)
        return VStack(alignment: .leading, spacing: PHSpacing.s) {
            HStack {
                Text("Host badges").font(.phTitle2).foregroundStyle(Color.phInk)
                Spacer()
                Text("\(list.filter(\.earned).count) of \(list.count)")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: PHSpacing.s) {
                ForEach(list) { badge in
                    VStack(spacing: 6) {
                        Image(systemName: badge.systemImage)
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(badge.earned ? Color.white : Color.phInk3)
                            .frame(width: 48, height: 48)
                            .background(badge.earned ? Color.phBrand : Color.phSand, in: Circle())
                        Text(badge.name).font(.phSubhead.weight(.semibold))
                            .foregroundStyle(badge.earned ? Color.phInk : Color.phInk2)
                        Text(badge.howToEarn).font(.phCaption).foregroundStyle(Color.phInk2)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 130)
                    .phCard(padding: PHSpacing.s)
                    .opacity(badge.earned ? 1 : 0.75)
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(badge.earned ? "Earned" : "Not earned yet")
                }
            }
        }
    }

    private func load() async {
        guard let uid = session.currentUser?.id else { return }
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            events = try await CommunityEventService().myEvents(hostId: uid)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't load your events. Pull down to try again."
        }
    }
}

/// One event card: picture, title, date, going count, status.
struct CommunityEventRow: View {
    let event: CommunityEvent
    var showsStatus = false

    var body: some View {
        HStack(spacing: 12) {
            CommunityEventThumbnail(event: event, size: 64)
            VStack(alignment: .leading, spacing: 4) {
                Text(event.title).font(.phHeadline).foregroundStyle(Color.phInk).lineLimit(1)
                Label(event.eventDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()),
                      systemImage: "calendar")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
                Label(event.status == .verified ? "\(event.going) / \(event.capacity) going" : "Not published yet",
                      systemImage: "person.2")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
            }
            Spacer(minLength: 0)
            if showsStatus {
                CommunityEventStatusPill(event: event)
            } else {
                Text("Free")
                    .font(.caption.weight(.semibold)).foregroundStyle(Color.phSuccess)
                    .padding(.horizontal, 8).padding(.vertical, 4)
                    .background(Color.phSuccessTint, in: RoundedRectangle(cornerRadius: PHRadius.s))
            }
        }
        .padding(PHSpacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .phCard(padding: 0)
        .accessibilityElement(children: .combine)
    }
}

struct CommunityEventStatusPill: View {
    let event: CommunityEvent

    private var colors: (Color, Color) {
        switch event.status {
        case .verified: event.isPast ? (.phInk2, .phSand) : (.phSuccess, .phSuccessTint)
        case .pending, .changesRequested: (.phWarning, .phWarningTint)
        case .rejected: (.phBrand, .phBrandTint)
        }
    }

    var body: some View {
        Text(event.statusLabel)
            .font(.caption.weight(.semibold))
            .foregroundStyle(colors.0)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(colors.1, in: RoundedRectangle(cornerRadius: PHRadius.s))
    }
}

/// The event's photo, or a soft green square with a tent (like the prototype).
struct CommunityEventThumbnail: View {
    let event: CommunityEvent
    var size: CGFloat? = 64
    var height: CGFloat? = nil

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.84, green: 0.91, blue: 0.80), Color(red: 0.62, green: 0.78, blue: 0.55)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            if let url = URL(string: event.photoURL), !event.photoURL.isEmpty {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill()
                    } else {
                        icon
                    }
                }
            } else {
                icon
            }
        }
        .frame(width: size, height: height ?? size)
        .frame(maxWidth: size == nil ? .infinity : nil)
        .clipShape(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .accessibilityHidden(true)
    }

    private var icon: some View {
        Image(systemName: "tent")
            .font(.system(size: (height ?? size ?? 64) * 0.3, weight: .semibold))
            .foregroundStyle(Color(red: 0.24, green: 0.45, blue: 0.2))
            .padding((height ?? size ?? 64) * 0.18)
            .background(Color.white.opacity(0.35), in: Circle())
    }
}
