import SwiftUI

struct MyBookingsView: View {
    @Environment(SessionStore.self) private var session
    @State private var viewModel = MyBookingsViewModel()
    @State private var bookingToCancel: Booking?
    @State private var bookAgainId: String?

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

                    if viewModel.isLoading && viewModel.bookings.isEmpty {
                        ProgressView()
                            .padding(.top, PHSpacing.xxl)
                    } else if viewModel.visibleBookings.isEmpty {
                        EmptyStateView(systemImage: viewModel.selectedTab.emptyIcon,
                                       title: viewModel.selectedTab.emptyTitle,
                                       message: viewModel.selectedTab.emptyMessage)
                            .padding(.top, PHSpacing.xxl)
                    } else {
                        ForEach(viewModel.visibleBookings) { booking in
                            BookingCard(booking: booking,
                                        tab: viewModel.selectedTab,
                                        onCancel: { bookingToCancel = booking },
                                        onBookAgain: { bookAgainId = booking.activityId })
                        }

                        if viewModel.selectedTab == .upcoming {
                            MessageBanner(text: "Free cancellation up to 48 hours before the start time.", style: .info)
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
        .confirmationDialog("Cancel this booking?",
                            isPresented: Binding(get: { bookingToCancel != nil },
                                                 set: { if !$0 { bookingToCancel = nil } }),
                            titleVisibility: .visible,
                            presenting: bookingToCancel) { booking in
            Button("Cancel booking", role: .destructive) {
                Task { await viewModel.cancel(booking) }
            }
            Button("Keep booking", role: .cancel) {}
        } message: { booking in
            Text("\(booking.activityTitle) on \(booking.dateText). Your spots will be given back.")
        }
        .navigationDestination(item: $bookAgainId) { activityId in
            BookingFlowView(listingId: activityId)
        }
        #if DEBUG
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink {
                    DevActivityPickerView()
                } label: {
                    Image(systemName: "hammer")
                }
                .accessibilityLabel("Test booking")
            }
        }
        #endif
    }
}

struct BookingCard: View {
    let booking: Booking
    let tab: BookingTab
    var onCancel: () -> Void = {}
    var onBookAgain: () -> Void = {}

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
                }

                Spacer(minLength: 0)

                TagView(booking.status.label, tone: statusTone)
            }

            actions
        }
        .phCard()
    }

    private var detailText: String {
        if booking.status == .waitlisted, let position = booking.waitlistPosition {
            return "You're #\(position) in line · \(booking.peopleText)"
        }
        return "\(booking.peopleText) · Ref \(booking.reference) · \(booking.paymentMethod.label)"
    }

    private var statusTone: TagView.Tone {
        switch booking.status {
        case .confirmed: .success
        case .waitlisted: .pending
        case .cancelled: .danger
        case .attended: .neutral
        }
    }

    // will sort out viewing, rescheduling, leaving the waitlist and rate are in sprint 3
    @ViewBuilder
    private var actions: some View {
        switch tab {
        case .upcoming:
            HStack(spacing: PHSpacing.xs) {
                CardButton(title: "View") {}
                CardButton(title: "Reschedule") {}
                CardButton(title: "Cancel", isDestructive: true, action: onCancel)
            }
        case .waitlist:
            CardButton(title: "Leave waitlist") {}
        case .past:
            HStack(spacing: PHSpacing.xs) {
                CardButton(title: "Rate", isPrimary: true) {}
                CardButton(title: "Add to log") {}
            }
        case .cancelled:
            CardButton(title: "Book again", action: onBookAgain)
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
                .frame(maxWidth: .infinity, minHeight: 40)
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
