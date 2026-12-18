import SwiftUI

/// My Bookings with the F15 Waitlist tab: upcoming bookings can be rescheduled or cancelled,
/// waitlist entries show the place in line, a live offer, and Leave waitlist.
/// Booking (F4) owns the rest of My Bookings; this screen merges into it.
struct BookingsAndWaitlistView: View {
    enum BookingsTab: String, CaseIterable, Identifiable {
        case upcoming = "Upcoming"
        case waitlist = "Waitlist"
        case past = "Past"
        case cancelled = "Cancelled"

        var id: Self { self }
    }

    @Environment(SessionStore.self) private var session
    @Environment(WaitlistStore.self) private var store

    @State private var tab: BookingsTab
    @State private var bookingToCancel: SlotBooking?
    @State private var entryToLeave: WaitlistEntry?
    @State private var offerEntry: WaitlistEntry?
    @State private var errorMessage: String?

    init(initialTab: BookingsTab = .upcoming) {
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: PHSpacing.xs) {
                        ForEach(BookingsTab.allCases) { item in
                            ChipView(chipTitle(item), isSelected: tab == item) { tab = item }
                        }
                    }
                }

                if let errorMessage {
                    MessageBanner(text: errorMessage)
                }

                if store.phase == .loading && store.bookings.isEmpty {
                    ProgressView().frame(maxWidth: .infinity).padding(.vertical, PHSpacing.xxl)
                } else if store.phase == .failed {
                    EmptyStateView(systemImage: "wifi.exclamationmark", title: "Couldn't load your bookings",
                                   message: "Check your connection and try again.", actionTitle: "Try again") {
                        Task { await store.load() }
                    }
                } else {
                    content
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.m)
            .padding(.bottom, PHSpacing.xxl)
        }
        .phScreenBackground()
        .navigationTitle("My bookings")
        .toolbar(.hidden, for: .tabBar)
        .refreshable { await store.load() }
        .task { await store.start(for: session.currentUser) }
        .waitlistToast()
        .phDialog(isPresented: isPresented($bookingToCancel)) { cancelDialog }
        .phDialog(isPresented: isPresented($entryToLeave)) { leaveDialog }
        .fullScreenCover(item: $offerEntry) { entry in
            SpotOfferView(entryId: entry.id ?? "")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .upcoming:
            list(store.upcomingBookings, empty: ("calendar", "No upcoming bookings", "Book an activity from Discover and it shows up here."))
        case .waitlist:
            waitlist
        case .past:
            list(store.pastBookings, empty: ("clock.arrow.circlepath", "No past bookings", "Activities you've been to show up here."),
                 showsActions: false)
        case .cancelled:
            list(store.cancelledBookings, empty: ("xmark.circle", "No cancelled bookings", "Bookings you cancel show up here."),
                 showsActions: false)
        }
    }

    @ViewBuilder
    private func list(_ bookings: [SlotBooking], empty: (String, String, String), showsActions: Bool = true) -> some View {
        if bookings.isEmpty {
            EmptyStateView(systemImage: empty.0, title: empty.1, message: empty.2)
                .padding(.top, PHSpacing.xl)
        } else {
            ForEach(bookings) { booking in
                BookingCard(booking: booking, isUpdated: store.wasRecentlyRescheduled(booking),
                            showsActions: showsActions) {
                    bookingToCancel = booking
                }
            }
        }
    }

    @ViewBuilder
    private var waitlist: some View {
        if store.activeEntries.isEmpty {
            EmptyStateView(systemImage: "person.badge.clock", title: "You're not on any waitlists",
                           message: "When a time is full, tap Join waitlist and we'll tell you if a spot opens.")
                .padding(.top, PHSpacing.xl)
        } else {
            ForEach(store.activeEntries) { entry in
                WaitlistCard(entry: entry, position: store.position(of: entry),
                             onOpenOffer: { offerEntry = entry },
                             onLeave: { entryToLeave = entry },
                             onSimulate: { simulate(entry) })
            }
        }
    }

    // MARK: Dialogs

    @ViewBuilder
    private var cancelDialog: some View {
        if let booking = bookingToCancel {
            PHDialogCard(systemImage: "calendar.badge.minus", iconTint: .phBrand, iconBackground: .phBrandTint,
                         title: "Cancel this booking?",
                         message: "\(booking.activityTitle) on \(ProviderDateFormat.session(booking.startDate)). "
                            + "Your \(booking.people == 1 ? "spot" : "\(booking.people) spots") will be offered to the next person on the waitlist.") {
                PHButton("Cancel booking") {
                    dismissDialog(isPresented($bookingToCancel))
                    run { try await store.cancel(booking) }
                }
                PHButton("Keep booking", kind: .ghost) { dismissDialog(isPresented($bookingToCancel)) }
            }
        }
    }

    @ViewBuilder
    private var leaveDialog: some View {
        if let entry = entryToLeave {
            PHDialogCard(systemImage: "person.badge.minus", title: "Leave the waitlist?",
                         message: "You'll lose your place in line for \(entry.activityTitle) on \(ProviderDateFormat.session(entry.startDate)).") {
                PHButton("Leave waitlist") {
                    dismissDialog(isPresented($entryToLeave))
                    run { try await store.leave(entry) }
                }
                PHButton("Stay in line", kind: .ghost) { dismissDialog(isPresented($entryToLeave)) }
            }
        }
    }

    // MARK: Helpers

    private func chipTitle(_ item: BookingsTab) -> String {
        guard item == .waitlist, !store.activeEntries.isEmpty else { return item.rawValue }
        return "\(item.rawValue) (\(store.activeEntries.count))"
    }

    private func simulate(_ entry: WaitlistEntry) {
        run { try await store.simulateCancellation(for: entry) }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        Task {
            do {
                try await action()
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func isPresented<Item>(_ item: Binding<Item?>) -> Binding<Bool> {
        Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })
    }
}
