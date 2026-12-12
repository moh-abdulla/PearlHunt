import SwiftUI

/// Choose a new slot: other sessions of the same activity with room for the whole group.
/// Confirming moves the booking and frees the old slot for the waitlist.
struct RescheduleView: View {
    let bookingId: String

    @Environment(WaitlistStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var slots: [ListingSlot] = []
    @State private var isLoading = true
    @State private var selectedId: String?
    @State private var isSaving = false
    @State private var errorMessage: String?

    var body: some View {
        Group {
            if let booking = store.booking(id: bookingId) {
                content(booking)
            } else {
                EmptyStateView(systemImage: "ticket", title: "Booking not found", message: "It may have been removed.")
            }
        }
        .phScreenBackground()
        .navigationTitle("Reschedule")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func content(_ booking: SlotBooking) -> some View {
        let selected = slots.first { $0.id == selectedId }
        return VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: PHSpacing.m) {
                    Text("Current booking").phOverline()
                    BookingCard(booking: booking, showsActions: false)

                    Text("Slots with room for \(booking.people == 1 ? "1 person" : "\(booking.people) people")")
                        .phOverline()
                    if isLoading {
                        ProgressView().frame(maxWidth: .infinity).padding(.vertical, PHSpacing.xl)
                    } else if slots.isEmpty {
                        EmptyStateView(systemImage: "calendar.badge.exclamationmark", title: "No other times",
                                       message: "There are no other sessions with enough spots right now. You can keep your booking or check back later.")
                    } else {
                        ForEach(slots) { slot in
                            SlotOptionRow(slot: slot, isSelected: slot.id == selectedId)
                                .onTapGesture { selectedId = slot.id }
                        }
                    }

                    if let selected {
                        changeSummary(from: booking, to: selected)
                    }
                    if let errorMessage {
                        MessageBanner(text: errorMessage)
                    }
                }
                .padding(.horizontal, PHSpacing.l)
                .padding(.vertical, PHSpacing.m)
            }

            BottomActionBar {
                PHButton("Confirm change", isLoading: isSaving) {
                    if let selected { confirm(booking, to: selected) }
                }
                .disabled(selected == nil)
            }
        }
        .task { await loadSlots(for: booking) }
    }

    /// Old slot and new slot side by side.
    private func changeSummary(from booking: SlotBooking, to slot: ListingSlot) -> some View {
        HStack(spacing: PHSpacing.s) {
            summaryColumn("From", date: booking.startDate, end: booking.endDate, struck: true)
            Image(systemName: "arrow.right")
                .foregroundStyle(Color.phBrand)
            summaryColumn("To", date: slot.startDate, end: slot.endDate, struck: false)
        }
        .phCard()
        .accessibilityElement(children: .combine)
    }

    private func summaryColumn(_ title: String, date: Date, end: Date, struck: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).phOverline()
            Text(ProviderDateFormat.weekdayDate(date))
                .font(.phHeadline)
                .strikethrough(struck, color: .phInk3)
            Text(ProviderDateFormat.timeRange(date, end))
                .font(.phSubhead)
                .strikethrough(struck, color: .phInk3)
        }
        .foregroundStyle(struck ? Color.phInk3 : Color.phInk)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func loadSlots(for booking: SlotBooking) async {
        do {
            slots = try await store.slots(activityId: booking.activityId)
                .filter { $0.id != booking.slotId && $0.startDate != booking.startDate && $0.spotsLeft >= booking.people }
        } catch {
            errorMessage = "Couldn't load other times. Try again."
        }
        isLoading = false
    }

    private func confirm(_ booking: SlotBooking, to slot: ListingSlot) {
        isSaving = true
        Task {
            defer { isSaving = false }
            do {
                try await store.reschedule(booking, to: slot)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                await loadSlots(for: booking)
            }
        }
    }
}
