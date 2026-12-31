import SwiftUI

/// F10 · Explorer side. Prototype: CommunityEventsCalendar / CommunityEventDetail / EventJoined.
/// Opened from the "Community events" card on Discover (F1). Shows verified events only.
struct CommunityEventsCalendarView: View {
    @State private var events: [CommunityEvent] = []
    @State private var month = Calendar.current.date(from: Calendar.current.dateComponents([.year, .month], from: .now)) ?? .now
    @State private var selectedDay: Date?
    @State private var isLoading = false
    @State private var loaded = false
    @State private var errorMessage: String?

    private let calendar = Calendar.current

    private var eventDays: Set<Date> {
        Set(events.map { calendar.startOfDay(for: $0.eventDate) })
    }

    private var shownEvents: [CommunityEvent] {
        if let selectedDay {
            return events.filter { calendar.isDate($0.eventDate, inSameDayAs: selectedDay) }
        }
        return events.filter { calendar.isDate($0.eventDate, equalTo: month, toGranularity: .month) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                monthHeader
                monthGrid
                    .phCard(padding: PHSpacing.s)

                HStack {
                    Text(selectedDay.map { $0.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)) }
                         ?? "All events in \(month.formatted(.dateTime.month(.wide)))")
                        .font(.phTitle2).foregroundStyle(Color.phInk)
                    Spacer()
                    if selectedDay != nil {
                        Button("Show all") { selectedDay = nil }
                            .font(.phSubhead.weight(.semibold))
                    }
                }

                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .font(.phFootnote).foregroundStyle(Color.phBrand)
                } else if isLoading && !loaded {
                    ProgressView().frame(maxWidth: .infinity)
                } else if shownEvents.isEmpty {
                    Text(events.isEmpty ? "No community events yet. Check back soon!" : "No events on this day.")
                        .font(.phSubhead).foregroundStyle(Color.phInk2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .phCard()
                }

                ForEach(shownEvents) { event in
                    NavigationLink {
                        CommunityEventDetailView(event: event) { updated in
                            if let i = events.firstIndex(where: { $0.id == updated.id }) { events[i] = updated }
                        }
                    } label: {
                        CommunityEventRow(event: event)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationTitle("Community events")
        .navigationBarTitleDisplayMode(.inline)
        .task { if !loaded { await load() } }
        .refreshable { await load() }
    }

    // MARK: Calendar

    private var monthHeader: some View {
        HStack {
            Button { changeMonth(-1) } label: {
                Image(systemName: "chevron.left").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Previous month")
            .disabled(calendar.isDate(month, equalTo: .now, toGranularity: .month))
            Spacer()
            Text(month.formatted(.dateTime.month(.wide).year())).font(.phHeadline).foregroundStyle(Color.phInk)
            Spacer()
            Button { changeMonth(1) } label: {
                Image(systemName: "chevron.right").frame(width: 44, height: 44)
            }
            .accessibilityLabel("Next month")
        }
    }

    private var monthGrid: some View {
        let symbols = calendar.veryShortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        let ordered = Array(symbols[first...] + symbols[..<first])
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 7), spacing: 6) {
            ForEach(Array(ordered.enumerated()), id: \.offset) { _, symbol in
                Text(symbol).font(.phCaption.weight(.semibold)).foregroundStyle(Color.phInk2)
            }
            ForEach(Array(daysInGrid.enumerated()), id: \.offset) { _, day in
                if let day {
                    dayCell(day)
                } else {
                    Color.clear.frame(height: 44)
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let hasEvent = eventDays.contains(calendar.startOfDay(for: day))
        let isSelected = selectedDay.map { calendar.isDate($0, inSameDayAs: day) } ?? false
        let isPast = day < calendar.startOfDay(for: .now)
        return Button {
            selectedDay = isSelected ? nil : day
        } label: {
            VStack(spacing: 2) {
                Text("\(calendar.component(.day, from: day))")
                    .font(.phSubhead.weight(hasEvent ? .bold : .regular))
                    .foregroundStyle(isSelected ? Color.white : (isPast ? Color.phInk3 : Color.phInk))
                Circle()
                    .fill(isSelected ? Color.white : Color.phBrand)
                    .frame(width: 5, height: 5)
                    .opacity(hasEvent ? 1 : 0)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(isSelected ? Color.phBrand : Color.clear, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.formatted(date: .complete, time: .omitted) + (hasEvent ? ", has events" : ""))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// The month's days, with blanks before the 1st so it starts on the right weekday.
    private var daysInGrid: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: month)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let days = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: leading) + days
    }

    private func changeMonth(_ delta: Int) {
        if let next = calendar.date(byAdding: .month, value: delta, to: month) {
            month = next
            selectedDay = nil
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false; loaded = true }
        do {
            events = try await CommunityEventService().calendarEvents()
            errorMessage = nil
            // Start on the month of the next event so the calendar isn't empty.
            if let next = events.first, !calendar.isDate(next.eventDate, equalTo: month, toGranularity: .month),
               let start = calendar.date(from: calendar.dateComponents([.year, .month], from: next.eventDate)) {
                month = start
            }
        } catch {
            errorMessage = "Couldn't load community events. Pull down to try again."
        }
    }
}

// MARK: - One event (Explorer)

struct CommunityEventDetailView: View {
    @Environment(SessionStore.self) private var session
    @State var event: CommunityEvent
    var onChange: (CommunityEvent) -> Void = { _ in }

    @State private var isWorking = false
    @State private var showJoined = false
    @State private var confirmLeave = false
    @State private var chat: Conversation?
    @State private var errorMessage: String?

    private var myId: String? { session.currentUser?.id }
    private var isGoing: Bool { event.isGoing(myId) }
    private var isHost: Bool { event.organizerId == myId }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                CommunityEventThumbnail(event: event, size: nil, height: 170)

                HStack(spacing: 6) {
                    tag("Community event", fg: .white, bg: .phBrand)
                    tag("Free", fg: .phSuccess, bg: .phSuccessTint)
                    tag("Verified", fg: .phSuccess, bg: .phSuccessTint)
                }

                Text(event.title).font(.phTitle1).foregroundStyle(Color.phInk)
                VStack(alignment: .leading, spacing: 6) {
                    Label(event.whenText, systemImage: "calendar")
                    Label(event.meetingPoint, systemImage: "mappin.and.ellipse")
                }
                .font(.phSubhead).foregroundStyle(Color.phInk2)

                HStack(spacing: 12) {
                    ChatAvatar(name: event.organizerName.isEmpty ? "Host" : event.organizerName, seed: event.organizerId, size: 42)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(event.organizerName.isEmpty ? "Community host" : event.organizerName) · Host")
                            .font(.phHeadline).foregroundStyle(Color.phInk)
                        Text(event.organizerCommunity.isEmpty ? "Community host" : event.organizerCommunity)
                            .font(.phFootnote).foregroundStyle(Color.phInk2)
                    }
                    Spacer()
                    if !isHost {
                        MessagePersonButton(userId: event.organizerId, name: event.organizerName)
                            .font(.phSubhead.weight(.semibold))
                    }
                }
                .phCard()

                if !event.details.isEmpty {
                    Text(event.details).font(.phBody).foregroundStyle(Color.phInk)
                }

                if isGoing {
                    Button {
                        openChat()
                    } label: {
                        Label("Open the event chat", systemImage: "bubble.left.and.bubble.right")
                            .font(.phSubhead.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }

                if let errorMessage {
                    Text(errorMessage).font(.phFootnote).foregroundStyle(Color.phBrand)
                }
            }
            .padding(PHSpacing.l)
        }
        .phScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: "Join me at “\(event.title)” on PearlHunt — \(event.whenText) at \(event.meetingPoint). It's free!") {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Share event")
            }
        }
        .safeAreaInset(edge: .bottom) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(event.isFull ? "Full" : "\(event.spotsLeft) spot\(event.spotsLeft == 1 ? "" : "s") left")
                        .font(.phHeadline).foregroundStyle(Color.phInk)
                    Text("\(event.going) going").font(.phFootnote).foregroundStyle(Color.phInk2)
                }
                Spacer()
                if isHost {
                    Text("Your event").font(.phSubhead.weight(.semibold)).foregroundStyle(Color.phInk2)
                } else if isGoing {
                    PHButton("You're going ✓", kind: .secondary) { confirmLeave = true }
                        .frame(maxWidth: 200)
                } else {
                    PHButton(event.isFull ? "Event is full" : "Join event", isLoading: isWorking) { join() }
                        .frame(maxWidth: 200)
                        .disabled(event.isFull || isWorking)
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.s)
            .background(Color.phBackground)
        }
        .confirmationDialog("Leave “\(event.title)”?", isPresented: $confirmLeave, titleVisibility: .visible) {
            Button("Leave event", role: .destructive) { leave() }
            Button("Stay", role: .cancel) {}
        } message: {
            Text("Your spot goes to someone else and you leave the event chat.")
        }
        .sheet(isPresented: $showJoined) {
            EventJoinedView(event: event) {
                showJoined = false
                openChat()
            }
        }
        .navigationDestination(item: $chat) { ChatView(conversation: $0) }
    }

    private func tag(_ text: String, fg: Color, bg: Color) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(fg)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(bg, in: RoundedRectangle(cornerRadius: PHRadius.s))
    }

    private func join() {
        guard let user = session.currentUser, let uid = user.id else { return }
        isWorking = true
        errorMessage = nil
        Task {
            do {
                try await CommunityEventService().join(event, uid: uid, name: user.fullName)
                event.attendeeIds.append(uid)
                event.attendeeNames[uid] = user.fullName
                onChange(event)
                showJoined = true
            } catch {
                errorMessage = "Couldn't join. The event may be full. Pull down on the calendar to refresh."
            }
            isWorking = false
        }
    }

    private func leave() {
        guard let uid = myId else { return }
        isWorking = true
        Task {
            do {
                try await CommunityEventService().leave(event, uid: uid)
                event.attendeeIds.removeAll { $0 == uid }
                event.attendeeNames[uid] = nil
                onChange(event)
            } catch {
                errorMessage = "Couldn't leave the event. \(error.localizedDescription)"
            }
            isWorking = false
        }
    }

    private func openChat() {
        Task {
            if let conversation = await CommunityEventService().existingChat(for: event) {
                chat = conversation
            } else {
                errorMessage = "The host hasn't opened the event chat yet. You'll be added when they do."
            }
        }
    }
}

/// "You're going!" (prototype: EventJoined).
struct EventJoinedView: View {
    @Environment(\.dismiss) private var dismiss
    let event: CommunityEvent
    let onOpenChat: () -> Void

    var body: some View {
        VStack(spacing: PHSpacing.l) {
            Spacer()
            Image(systemName: "checkmark")
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Color.phSuccess)
                .frame(width: 88, height: 88)
                .background(Color.phSuccessTint, in: Circle())
                .accessibilityHidden(true)
            VStack(spacing: PHSpacing.s) {
                Text("You're going!").font(.phTitle1).foregroundStyle(Color.phInk)
                Text("“\(event.title)”\n\(event.whenText)\n\(event.meetingPoint)")
                    .font(.phBody).foregroundStyle(Color.phInk2)
                    .multilineTextAlignment(.center)
                Text("The host will send updates in the event chat.")
                    .font(.phFootnote).foregroundStyle(Color.phInk2)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            VStack(spacing: 10) {
                PHButton("Open event chat", systemImage: "bubble.left.and.bubble.right") { onOpenChat() }
                PHButton("Done", kind: .secondary) { dismiss() }
            }
        }
        .padding(PHSpacing.l)
        .phScreenBackground()
        .presentationDetents([.large])
    }
}
