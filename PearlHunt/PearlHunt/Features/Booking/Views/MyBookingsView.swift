import SwiftUI

struct MyBookingsView: View {
    @Environment(SessionStore.self) private var session
    @State private var viewModel = MyBookingsViewModel()
    @State private var bookingToView: Booking?
    @State private var bookingToReschedule: Booking?
    @State private var bookAgainId: String?
    @State private var bookingToLog: Booking?
    @State private var bookingToRate: Booking?

    var body: some View {
        VStack(spacing: 0) {
            Picker("Bookings", selection: $viewModel.selectedTab) {
                ForEach(BookingTab.allCases) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, PHSpacing.l)
            .padding(.vertical, PHSpacing.s)

            ScrollView {
                LazyVStack(spacing: PHSpacing.m) {
                    if let error = viewModel.errorMessage {
                        MessageBanner(text: error)
                    }

                    if viewModel.selectedTab == .upcoming {
                        ForEach(viewModel.recentlyPromoted) { booking in
                            MessageBanner(text: goodNewsText(for: booking), style: .success)
                        }
                    }

                    if viewModel.isLoading && viewModel.bookings.isEmpty {
                        ProgressView()
                            .padding(.top, PHSpacing.xxl)
                    } else if viewModel.visibleBookings.isEmpty {
                        // if loading failed the error above says so, it doesn't mean there are no bookings
                        if viewModel.errorMessage == nil {
                            EmptyStateView(systemImage: viewModel.selectedTab.emptyIcon,
                                           title: viewModel.selectedTab.emptyTitle,
                                           message: viewModel.selectedTab.emptyMessage)
                                .padding(.top, PHSpacing.xxl)
                        }
                    } else {
                        ForEach(viewModel.visibleBookings) { booking in
                            MyBookingCard(booking: booking,
                                          tab: viewModel.selectedTab,
                                          onView: { bookingToView = booking },
                                          onReschedule: { bookingToReschedule = booking },
                                          onCancel: { Task { await viewModel.cancel(booking) } },
                                          onKeepNewTime: { Task { await viewModel.acceptMovedTime(booking) } },
                                          onLeaveWaitlist: { Task { await viewModel.leaveWaitlist(booking) } },
                                          onBookAgain: { bookAgainId = booking.activityId },
                                          isLogged: viewModel.loggedBookingIds.contains(booking.id ?? ""),
                                          onAddToLog: { bookingToLog = booking },
                                          onRate: { bookingToRate = booking })
                        }

                        if viewModel.selectedTab == .upcoming {
                            CancellationPolicyView(steps: CancellationPolicy.generalSteps,
                                                   title: "Cancellation policy",
                                                   note: CancellationPolicy.generalNote)
                                .phCard()
                        }
                        if viewModel.selectedTab == .waitlist {
                            MessageBanner(text: "If someone cancels, the first person in line whose group fits gets the spot. You're then booked automatically: the 50% deposit is charged to the card you added and you pay the rest at the venue.", style: .info)
                        }
                    }
                }
                .padding(PHSpacing.l)
                .animation(.snappy, value: viewModel.selectedTab)
            }
            .refreshable { await viewModel.load(userId: session.currentUser?.id) }
        }
        .phScreenBackground()
        .navigationTitle("My bookings")
        .task { await viewModel.load(userId: session.currentUser?.id) }
        .navigationDestination(item: $bookingToView) { booking in
            BookingReceiptView(booking: booking)
        }
        .navigationDestination(item: $bookingToReschedule) { booking in
            RescheduleView(booking: booking) { moved in
                viewModel.replace(moved)
            }
        }
        .navigationDestination(item: $bookAgainId) { activityId in
            BookingFlowView(listingId: activityId, finishTitle: "Back to my bookings")
        }
        // coming back from Book again, so the new booking shows up
        .onChange(of: bookAgainId) { _, id in
            if id == nil {
                Task { await viewModel.load(userId: session.currentUser?.id) }
            }
        }
        // Rate opens the reviews screen (Feature 7) for that activity
        .navigationDestination(item: $bookingToRate) { booking in
            ActivityReviewsView(listingId: booking.activityId)
        }
        // the Add to log button opens the hobby log's new entry screen (Feature 4), filled in from the booking
        .sheet(item: $bookingToLog) { booking in
            NewEntryView(booking: booking) { _ in
                viewModel.markLogged(booking)
            }
        }
    }

    private func goodNewsText(for booking: Booking) -> String {
        let start = "Good news! A spot opened for \(booking.activityTitle) on \(booking.dateText), so you're off the waitlist and booked."
        if booking.amountPaid > 0 {
            return "\(start) Your \(booking.amountPaid.bhdText) deposit was charged, and you pay the rest at the venue."
        }
        return "\(start) You pay at the venue."
    }
}

struct MyBookingCard: View {
    let booking: Booking
    let tab: BookingTab
    var onView: () -> Void = {}
    var onReschedule: () -> Void = {}
    // these run after the user confirms in the popup
    var onCancel: () -> Void = {}
    var onKeepNewTime: () -> Void = {}
    var onLeaveWaitlist: () -> Void = {}
    var onBookAgain: () -> Void = {}
    var isLogged = false
    var onAddToLog: () -> Void = {}
    var onRate: () -> Void = {}

    // the "are you sure?" popups are attached to the buttons themselves,
    // so they open from the booking that was tapped and not the middle of the screen
    @State private var confirmCancel = false
    @State private var confirmLeave = false

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            HStack(alignment: .top, spacing: PHSpacing.s) {
                CategoryThumbnail(category: booking.activityCategory)

                VStack(alignment: .leading, spacing: 3) {
                    Text(booking.activityTitle)
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)
                    Text("\(booking.dateText) · \(booking.timeText)")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                    Text(detailText)
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                    if let changeText {
                        Text(changeText)
                            .font(.phCaption)
                            .foregroundStyle(Color.phInk3)
                    }
                }

                Spacer(minLength: 0)

                TagView(booking.status.label, tone: statusTone)
            }

            actions
        }
        .phCard()
    }

    private var canCancel: Bool {
        CancellationPolicy.canCancel(booking)
    }

    private var canReschedule: Bool {
        CancellationPolicy.canReschedule(booking)
    }

    private var detailText: String {
        if booking.status == .waitlisted {
            return "You're #\(booking.waitlistPosition ?? 1) in line · \(booking.peopleText)"
        }
        if booking.status == .cancelled, let refund = booking.refundAmount, refund > 0 {
            return "\(booking.peopleText) · Refunded \(refund.bhdText)"
        }
        let payment = booking.paymentStatus == .depositPaid ? "Deposit paid" : booking.paymentMethod.label
        return "\(booking.peopleText) · Ref \(booking.reference) · \(payment)"
    }

    // a small line for bookings that were moved or came off the waitlist
    private var changeText: String? {
        guard booking.status == .confirmed || booking.status == .attended else { return nil }
        if let rescheduledAt = booking.rescheduledAt {
            return "Rescheduled on \(rescheduledAt.dayAndTime24Text)"
        }
        return booking.promotedFromWaitlist == true ? "Off the waitlist" : nil
    }

    // why the buttons on an upcoming booking are off
    private var limitText: String {
        if booking.startDate <= .now { return "This session has started." }
        return canCancel
            ? "Too close to the start to reschedule. You can still cancel in your free hour."
            : "Too close to the start to cancel or reschedule."
    }

    private var statusTone: TagView.Tone {
        switch booking.status {
        case .confirmed: .success
        case .waitlisted: .pending
        case .cancelled: .danger
        case .attended: .neutral
        }
    }

    // the buttons on each card depend on which tab it's in
    @ViewBuilder
    private var actions: some View {
        switch tab {
        case .upcoming:
            VStack(alignment: .leading, spacing: PHSpacing.xs) {
                if booking.needsMoveAnswer {
                    MessageBanner(text: "The provider moved this session to the time above. Keep it, pick another time, or cancel for a full refund.", style: .info)
                    CardButton(title: "Keep the new time", isPrimary: true, action: onKeepNewTime)
                }
                HStack(spacing: PHSpacing.xs) {
                    CardButton(title: "View", action: onView)
                    CardButton(title: "Reschedule", action: onReschedule)
                        .disabled(!canReschedule)
                        .opacity(canReschedule ? 1 : 0.4)
                    CardButton(title: "Cancel", isDestructive: true) { confirmCancel = true }
                        .confirmationDialog("Cancel this booking?", isPresented: $confirmCancel, titleVisibility: .visible) {
                            Button("Cancel booking", role: .destructive, action: onCancel)
                            Button("Keep booking", role: .cancel) {}
                        } message: {
                            Text("\(booking.activityTitle) on \(booking.dateText). \(CancellationPolicy.cancelMessage(for: booking))")
                        }
                        .disabled(!canCancel)
                        .opacity(canCancel ? 1 : 0.4)
                }
                if !canReschedule {
                    Text(limitText)
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk3)
                }
            }
        case .waitlist:
            CardButton(title: "Leave waitlist", isDestructive: true) { confirmLeave = true }
                .confirmationDialog("Leave the waitlist?", isPresented: $confirmLeave, titleVisibility: .visible) {
                    Button("Leave waitlist", role: .destructive, action: onLeaveWaitlist)
                    Button("Stay in line", role: .cancel) {}
                } message: {
                    Text("You'll lose your place (#\(booking.waitlistPosition ?? 1)) for \(booking.activityTitle) on \(booking.dateText).")
                }
        case .past:
            VStack(alignment: .leading, spacing: PHSpacing.xs) {
                HStack(spacing: PHSpacing.xs) {
                    CardButton(title: "View", action: onView)
                    CardButton(title: "Rate", isPrimary: true, action: onRate)
                    CardButton(title: isLogged ? "In your log" : "Add to log", action: onAddToLog)
                        .disabled(isLogged)
                        .opacity(isLogged ? 0.5 : 1)
                }
                if booking.status != .attended {
                    Text("You can write a review once the provider marks you as attended.")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk3)
                }
            }
        case .cancelled:
            HStack(spacing: PHSpacing.xs) {
                CardButton(title: "View", action: onView)
                CardButton(title: "Book again", action: onBookAgain)
            }
        }
    }
}

// it's smaller than PHButton so three fit on one row
private struct CardButton: View {
    let title: String
    var isPrimary = false
    var isDestructive = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.phCallout)
                .foregroundStyle(foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(background, in: RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))
                .overlay {
                    if !isPrimary && !isDestructive {
                        RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous)
                            .strokeBorder(Color.phInk, lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private var foreground: Color {
        if isPrimary { return .white }
        if isDestructive { return .phBrand }
        return .phInk
    }

    private var background: Color {
        if isPrimary { return .phBrand }
        if isDestructive { return .phBrandTint }
        return .phSurface
    }
}

#Preview {
    NavigationStack { MyBookingsView() }
        .environment(SessionStore())
}
