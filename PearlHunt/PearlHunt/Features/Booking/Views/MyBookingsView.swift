
import SwiftUI

struct MyBookingsView: View {
    @State private var viewModel = MyBookingsViewModel()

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
                    if viewModel.visibleBookings.isEmpty {
                        EmptyStateView(systemImage: viewModel.selectedTab.emptyIcon,
                                       title: viewModel.selectedTab.emptyTitle,
                                       message: viewModel.selectedTab.emptyMessage)
                            .padding(.top, PHSpacing.xxl)
                    } else {
                        ForEach(viewModel.visibleBookings) { booking in
                            BookingCard(booking: booking, tab: viewModel.selectedTab)
                        }

                        if viewModel.selectedTab == .upcoming {
                            MessageBanner(text: "Free cancellation up to 48 hours before the start time.", style: .info)
                        }
                    }
                }
                .padding(PHSpacing.l)
                .animation(.snappy, value: viewModel.selectedTab)
            }
        }
        .phScreenBackground()
        .navigationTitle("My bookings")
        .onAppear { viewModel.load() }
    }
}

struct BookingCard: View {
    let booking: Booking
    let tab: BookingTab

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
        return "\(booking.peopleText) · Ref \(booking.reference)"
    }

    private var statusTone: TagView.Tone {
        switch booking.status {
        case .confirmed: .success
        case .waitlisted: .pending
        case .cancelled: .danger
        case .attended: .neutral
        }
    }

    // buttons are wired up in future sprint
    @ViewBuilder
    private var actions: some View {
        switch tab {
        case .upcoming:
            HStack(spacing: PHSpacing.xs) {
                CardButton(title: "View") {}
                CardButton(title: "Reschedule") {}
                CardButton(title: "Cancel", isDestructive: true) {}
            }
        case .waitlist:
            CardButton(title: "Leave waitlist") {}
        case .past:
            HStack(spacing: PHSpacing.xs) {
                CardButton(title: "Rate", isPrimary: true) {}
                CardButton(title: "Add to log") {}
            }
        case .cancelled:
            CardButton(title: "Book again") {}
        }
    }
}

// this is smaller than the PHButton so three fit on one row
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
}
