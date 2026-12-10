import SwiftUI

/// A booking opened from My Bookings: photo, activity, date, time, people and reference,
/// with Reschedule and Cancel booking.
struct BookingDetailsView: View {
    let bookingId: String

    @Environment(WaitlistStore.self) private var store
    @Environment(DiscoveryStore.self) private var discovery
    @Environment(\.dismiss) private var dismiss
    @State private var showCancel = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let booking = store.booking(id: bookingId) {
                content(booking)
            } else {
                EmptyStateView(systemImage: "ticket", title: "Booking not found",
                               message: "It may have been removed.")
            }
        }
        .phScreenBackground()
        .navigationTitle("Booking details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .waitlistToast()
    }

    private func content(_ booking: SlotBooking) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    ListingBanner(category: ActivityCategory.from(booking.activityCategory),
                                  photoURL: discovery.listing(id: booking.activityId)?.photoURLs.first)

                    VStack(alignment: .leading, spacing: PHSpacing.xxs) {
                        HStack(spacing: PHSpacing.xs) {
                            TagView(booking.status == "cancelled" ? "Cancelled" : "Confirmed",
                                    tone: booking.status == "cancelled" ? .danger : .success)
                            if store.wasRecentlyRescheduled(booking) { TagView("Updated", tone: .info) }
                        }
                        Text(booking.activityTitle)
                            .font(.phTitle1)
                            .foregroundStyle(Color.phInk)
                        Text("by \(booking.providerName)")
                            .font(.phSubhead)
                            .foregroundStyle(Color.phInk2)
                    }

                    VStack(spacing: PHSpacing.s) {
                        SummaryRow(label: "Date", value: ProviderDateFormat.weekdayDate(booking.startDate))
                        SummaryRow(label: "Time", value: ProviderDateFormat.timeRange(booking.startDate, booking.endDate))
                        SummaryRow(label: "People", value: "\(booking.people)")
                        SummaryRow(label: "Location", value: booking.location)
                        Divider()
                        SummaryRow(label: "Total", value: "BHD " + booking.totalPrice.formatted(.number.precision(.fractionLength(0...3))),
                                   emphasised: true)
                    }
                    .phCard()

                    VStack(spacing: PHSpacing.xxs) {
                        Text("Booking reference")
                            .phOverline()
                        Text(booking.reference)
                            .font(.system(.title, design: .monospaced, weight: .bold))
                            .foregroundStyle(Color.phInk)
                        Text("Show this at the activity.")
                            .font(.phFootnote)
                            .foregroundStyle(Color.phInk3)
                    }
                    .frame(maxWidth: .infinity)
                    .phCard()

                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.m)
            }

            if booking.status == "confirmed" && booking.startDate > .now {
                BottomActionBar {
                    NavigationLink(value: DiscoveryRoute.reschedule(bookingId)) {
                        Text("Reschedule").font(.phButton).frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(PHButtonStyle(kind: .primary))
                    PHButton("Cancel booking", kind: .ghost) { showCancel = true }
                }
            }
        }
        .phDialog(isPresented: $showCancel) {
            PHDialogCard(systemImage: "calendar.badge.minus", iconTint: .phBrand, iconBackground: .phBrandTint,
                         title: "Cancel this booking?",
                         message: "Your \(booking.people == 1 ? "spot" : "\(booking.people) spots") will be offered to the next person on the waitlist.") {
                PHButton("Cancel booking") {
                    dismissDialog($showCancel)
                    Task {
                        do {
                            try await store.cancel(booking)
                            dismiss()
                        } catch {
                            errorMessage = "Couldn't cancel the booking. Try again."
                        }
                    }
                }
                PHButton("Keep booking", kind: .ghost) { dismissDialog($showCancel) }
            }
        }
    }
}
