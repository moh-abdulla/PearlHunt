import SwiftUI

/// A booking in My Bookings: activity, date, people and reference, with View / Reschedule / Cancel.
struct BookingCard: View {
    let booking: SlotBooking
    var isUpdated = false
    var showsActions = true
    var onCancel: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            HStack(alignment: .top, spacing: PHSpacing.s) {
                ListingThumbnail(category: ActivityCategory.from(booking.activityCategory), size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: PHSpacing.xs) {
                        Text(booking.activityTitle)
                            .font(.phHeadline)
                            .foregroundStyle(Color.phInk)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        if isUpdated { TagView("Updated", tone: .info) }
                        statusTag
                    }
                    Text(ProviderDateFormat.session(booking.startDate))
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                    Text("\(booking.people == 1 ? "1 person" : "\(booking.people) people") • \(booking.reference)")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk3)
                }
            }

            if showsActions {
                HStack(spacing: PHSpacing.xs) {
                    NavigationLink(value: DiscoveryRoute.bookingDetails(booking.id ?? "")) {
                        actionLabel("View")
                    }
                    .buttonStyle(PHButtonStyle(kind: .secondary))
                    NavigationLink(value: DiscoveryRoute.reschedule(booking.id ?? "")) {
                        actionLabel("Reschedule")
                    }
                    .buttonStyle(PHButtonStyle(kind: .secondary))
                    Button(action: onCancel) { actionLabel("Cancel") }
                        .buttonStyle(PHButtonStyle(kind: .ghost))
                }
            }
        }
        .phCard()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var statusTag: some View {
        switch booking.status {
        case "cancelled": TagView("Cancelled", tone: .danger)
        case "attended": TagView("Attended", tone: .success)
        default: EmptyView()
        }
    }

    private func actionLabel(_ title: String) -> some View {
        Text(title)
            .font(.phCallout)
            .frame(maxWidth: .infinity, minHeight: 40)
    }
}

/// A waitlist entry: Waiting or Spot available, the place in line, and Leave waitlist.
struct WaitlistCard: View {
    let entry: WaitlistEntry
    let position: Int?
    var onOpenOffer: () -> Void
    var onLeave: () -> Void
    var onSimulate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.s) {
            HStack(alignment: .top, spacing: PHSpacing.s) {
                ListingThumbnail(category: ActivityCategory.from(entry.activityCategory), size: 56)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: PHSpacing.xs) {
                        Text(entry.activityTitle)
                            .font(.phHeadline)
                            .foregroundStyle(Color.phInk)
                            .lineLimit(2)
                        Spacer(minLength: 0)
                        if entry.hasLiveOffer {
                            TagView("Spot available", tone: .success)
                        } else {
                            TagView("Waiting", tone: .pending)
                        }
                    }
                    Text(ProviderDateFormat.session(entry.startDate))
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                    Text(entry.peopleText)
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk3)
                }
            }

            if entry.hasLiveOffer, let expires = entry.offerExpiresAt {
                Button(action: onOpenOffer) {
                    HStack {
                        Image(systemName: "timer")
                        Text("Confirm your spot")
                        Spacer()
                        Text(timerInterval: Date.now...max(expires, .now), countsDown: true)
                            .monospacedDigit()
                    }
                    .font(.phButton)
                    .padding(.horizontal, PHSpacing.m)
                    .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(PHButtonStyle(kind: .primary))
            } else {
                HStack(spacing: PHSpacing.xs) {
                    Image(systemName: "person.3.sequence")
                        .foregroundStyle(Color.phWarning)
                    Text(positionText)
                        .font(.phSubhead.weight(.semibold))
                        .foregroundStyle(Color.phInk)
                    Spacer()
                    Button("Leave waitlist", action: onLeave)
                        .font(.phCallout)
                        .foregroundStyle(Color.phBrand)
                }
                .padding(PHSpacing.s)
                .background(Color.phWarningTint, in: RoundedRectangle(cornerRadius: PHRadius.s, style: .continuous))

                // Demo helper: there's no second phone to cancel from in the presentation.
                Button(action: onSimulate) {
                    Label("Simulate a cancellation (demo)", systemImage: "wand.and.stars")
                        .font(.phFootnote)
                }
                .foregroundStyle(Color.phInk3)
            }
        }
        .phCard()
    }

    private var positionText: String {
        guard let position else { return "In line" }
        return position == 1 ? "You're next in line (#1)" : "#\(position) in line"
    }
}

/// One time slot to pick from: open slots show the spots left, full slots are dashed.
struct SlotOptionRow: View {
    let slot: ListingSlot
    let isSelected: Bool
    var isOnWaitlist = false
    var showsDate = true

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                .font(.title3)
                .foregroundStyle(isSelected ? Color.phBrand : Color.phInk3)
            VStack(alignment: .leading, spacing: 2) {
                if showsDate {
                    Text(ProviderDateFormat.weekdayDate(slot.startDate))
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)
                }
                Text(ProviderDateFormat.timeRange(slot.startDate, slot.endDate))
                    .font(showsDate ? .phSubhead : .phHeadline)
                    .foregroundStyle(showsDate ? Color.phInk2 : Color.phInk)
            }
            Spacer()
            if isOnWaitlist {
                TagView("On waitlist", tone: .pending)
            } else if slot.isFull {
                TagView("Full", tone: .danger)
            } else {
                Text(slot.spotsLeft == 1 ? "1 spot left" : "\(slot.spotsLeft) spots left")
                    .font(.phSubhead)
                    .foregroundStyle(slot.spotsLeft <= 2 ? Color.phWarning : Color.phSuccess)
            }
        }
        .padding(PHSpacing.m)
        .background(isSelected ? Color.phBrandTint : Color.phSurface,
                    in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                .strokeBorder(isSelected ? Color.phBrand : Color.phLine,
                              style: StrokeStyle(lineWidth: isSelected ? 1.5 : 1, dash: slot.isFull ? [6, 4] : []))
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }
}

/// A label / value row in a summary card, e.g. "Date   Sat 14 Nov".
struct SummaryRow: View {
    let label: String
    let value: String
    var emphasised = false

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .foregroundStyle(Color.phInk2)
            Spacer()
            Text(value)
                .foregroundStyle(Color.phInk)
                .fontWeight(emphasised ? .semibold : .regular)
                .multilineTextAlignment(.trailing)
        }
        .font(emphasised ? .phHeadline : .phSubhead)
    }
}

/// Shows the store's toast at the bottom of a screen and hides it after a few seconds.
struct WaitlistToastModifier: ViewModifier {
    @Environment(WaitlistStore.self) private var store

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottom) {
                if let toast = store.toast {
                    ToastView(text: toast)
                        .padding(.horizontal, PHSpacing.l)
                        .padding(.bottom, PHSpacing.s)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                        .task(id: toast) {
                            try? await Task.sleep(for: .seconds(3.5))
                            withAnimation(.snappy) { if store.toast == toast { store.toast = nil } }
                        }
                }
            }
            .animation(.snappy, value: store.toast)
    }
}

extension View {
    func waitlistToast() -> some View { modifier(WaitlistToastModifier()) }
}
