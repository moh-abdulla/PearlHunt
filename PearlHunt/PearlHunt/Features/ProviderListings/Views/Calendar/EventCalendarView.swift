import SwiftUI

/// The provider's Calendar tab. Week view groups each day's sessions; month view shows a grid
/// with dots on days that have sessions. Every card shows people booked against capacity.
struct EventCalendarView: View {
    enum Mode: String, CaseIterable {
        case week = "Week"
        case month = "Month"
    }

    @Environment(SessionStore.self) private var session
    @Environment(ProviderStore.self) private var store
    @State private var mode: Mode = .week
    @State private var weekStart = ProviderDateFormat.week(containing: .now).start
    @State private var month = Date.now
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)

    private let calendar = ProviderDateFormat.calendar

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    header

                    switch mode {
                    case .week: weekContent
                    case .month: monthContent
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.bottom, PHSpacing.xl)
                .animation(.snappy, value: mode)
            }
            .phScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await store.load(for: session.currentUser) }
            .task {
                if !store.hasLoaded { await store.load(for: session.currentUser) }
            }
            .navigationDestination(for: ProviderRoute.self) { $0.destination }
        }
    }

    private var header: some View {
        HStack {
            Text("Calendar")
                .font(.phTitle1)
                .foregroundStyle(Color.phInk)
            Spacer()
            Menu {
                Picker("View", selection: $mode) {
                    ForEach(Mode.allCases, id: \.self) { Text($0.rawValue) }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(mode.rawValue)
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                }
                .font(.phCallout)
                .foregroundStyle(Color.phBackground)
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .background(Color.phInk, in: Capsule())
            }
            .accessibilityLabel("View: \(mode.rawValue)")
        }
        .padding(.top, PHSpacing.s)
    }

    // MARK: Week

    private var week: DateInterval {
        DateInterval(start: weekStart, duration: 7 * 86_400)
    }

    private var weekContent: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            HStack {
                arrowButton("chevron.left", label: "Previous week") { moveWeek(by: -1) }
                Spacer()
                Text(ProviderDateFormat.range(week))
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                Spacer()
                arrowButton("chevron.right", label: "Next week") { moveWeek(by: 1) }
            }

            let days = daysWithSlots(in: week)
            if days.isEmpty {
                EmptyStateView(systemImage: "calendar",
                               title: "No sessions this week",
                               message: "Sessions you add to your listings will show up here.")
            } else {
                ForEach(days, id: \.self) { day in
                    Text(ProviderDateFormat.dayHeading(day)).phOverline()
                    ForEach(slots(on: day)) { slot in
                        sessionLink(slot)
                    }
                }
            }
        }
    }

    private func moveWeek(by weeks: Int) {
        withAnimation(.snappy) {
            weekStart = calendar.date(byAdding: .weekOfYear, value: weeks, to: weekStart) ?? weekStart
        }
    }

    // MARK: Month

    private var monthContent: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            MonthCalendarView(month: $month,
                              currentDay: selectedDay,
                              eventDays: Set(store.slots.map { Calendar.current.startOfDay(for: $0.startDate) }),
                              allowsPastDays: true) { day in
                selectedDay = day
            }
            .phCard(padding: PHSpacing.s)

            Text(ProviderDateFormat.dayHeading(selectedDay)).phOverline()

            let daySlots = slots(on: selectedDay)
            if daySlots.isEmpty {
                Text("No sessions on this day.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
            } else {
                ForEach(daySlots) { sessionLink($0) }
            }
        }
    }

    // MARK: Helpers

    @ViewBuilder
    private func sessionLink(_ slot: ListingSlot) -> some View {
        if let id = slot.id {
            NavigationLink(value: ProviderRoute.session(id)) {
                EventSlotCard(slot: slot, listingStatus: store.listing(id: slot.activityId)?.status)
            }
            .buttonStyle(.plain)
        }
    }

    private func slots(on day: Date) -> [ListingSlot] {
        store.slots.filter { Calendar.current.isDate($0.startDate, inSameDayAs: day) }
    }

    private func daysWithSlots(in interval: DateInterval) -> [Date] {
        let days = store.slots
            .filter { interval.contains($0.startDate) }
            .map { Calendar.current.startOfDay(for: $0.startDate) }
        return Array(Set(days)).sorted()
    }

    private func arrowButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color.phInk)
                .frame(width: 36, height: 36)
                .background(Color.phSurface, in: Circle())
                .overlay(Circle().strokeBorder(Color.phLine))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// A session card: activity, start time, booked out of capacity ("Full" when no spots are left)
/// and a capacity bar that fills as people book.
struct EventSlotCard: View {
    let slot: ListingSlot
    /// Sessions of a listing that isn't live yet (pending or rejected) are tagged so they don't
    /// look bookable; sessions that have finished say "Ended".
    var listingStatus: ListingStatus? = nil

    private var tag: String? {
        if slot.endDate <= .now { return "Ended" }
        switch listingStatus {
        case .pending: return "Awaiting approval"
        case .rejected: return "Not approved"
        case .archived: return "Archived"
        default: return nil
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.xs) {
            if let tag {
                Text(tag)
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.phSand, in: Capsule())
            }
            HStack {
                Text(slot.activityTitle)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                    .lineLimit(2)
                Spacer()
                Label(ProviderDateFormat.time(slot.startDate), systemImage: "clock")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
            }
            HStack {
                Text("Booked")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                Spacer()
                Text(slot.isFull ? "\(slot.bookedCount) / \(slot.capacity) • Full" : "\(slot.bookedCount) / \(slot.capacity)")
                    .font(.phHeadline)
                    .foregroundStyle(slot.isFull ? Color.phBrand : Color.phInk)
            }
            CapacityBar(ratio: slot.fillRatio, isFull: slot.isFull)
        }
        .phCard(padding: PHSpacing.m)
        .opacity(slot.endDate <= .now ? 0.6 : 1)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// The thin bar under each session showing how full it is.
struct CapacityBar: View {
    let ratio: Double
    let isFull: Bool

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.phSand)
                Capsule()
                    .fill(isFull ? Color.phBrand : Color.phInk)
                    .frame(width: proxy.size.width * ratio)
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

#Preview {
    EventCalendarView()
        .environment(SessionStore())
        .environment(ProviderStore())
}
