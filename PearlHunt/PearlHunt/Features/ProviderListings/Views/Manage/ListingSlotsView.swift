import SwiftUI

/// Manage dates & slots for a live listing: pick a day on the calendar, see its sessions,
/// and add new time slots (optionally repeating every week).
struct ListingSlotsView: View {
    let listingId: String

    @Environment(ProviderStore.self) private var store
    @State private var month = Date.now
    @State private var selectedDay = Calendar.current.startOfDay(for: .now)
    @State private var isAddingSlot = false
    @State private var errorMessage: String?

    private var listing: Listing? { store.listing(id: listingId) }

    private var listingSlots: [ListingSlot] {
        store.slots.filter { $0.activityId == listingId }
    }

    private var daySlots: [ListingSlot] {
        listingSlots.filter { Calendar.current.isDate($0.startDate, inSameDayAs: selectedDay) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PHSpacing.m) {
                MonthCalendarView(month: $month,
                                  currentDay: selectedDay,
                                  eventDays: Set(listingSlots.map { Calendar.current.startOfDay(for: $0.startDate) })) { day in
                    selectedDay = day
                }
                .phCard(padding: PHSpacing.s)

                Text(ProviderDateFormat.dayHeading(selectedDay)).phOverline()

                if daySlots.isEmpty {
                    Text("No sessions on this day yet.")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                }

                ForEach(daySlots) { slot in
                    HStack(spacing: PHSpacing.s) {
                        Image(systemName: "clock").foregroundStyle(Color.phInk2)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ProviderDateFormat.timeRange(slot.startDate, slot.endDate))
                                .font(.phBody)
                                .foregroundStyle(Color.phInk)
                            Text("\(slot.bookedCount) / \(slot.capacity) booked")
                                .font(.phFootnote)
                                .foregroundStyle(Color.phInk2)
                        }
                        Spacer()
                        if slot.bookedCount == 0 {
                            Button {
                                Task { await delete(slot) }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(Color.phInk2)
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove slot")
                        }
                    }
                    .phCard(padding: PHSpacing.s)
                }

                PHButton("+ Add time slot", kind: .secondary) { isAddingSlot = true }
                    .disabled(selectedDay < Calendar.current.startOfDay(for: .now))

                if let errorMessage {
                    MessageBanner(text: errorMessage)
                }
            }
            .padding(.horizontal, PHSpacing.l)
            .padding(.bottom, PHSpacing.xl)
        }
        .phScreenBackground()
        .navigationTitle("Dates & slots")
        .toolbarTitleDisplayMode(.inlineLarge)
        .toolbar(.hidden, for: .tabBar)
        .sheet(isPresented: $isAddingSlot) {
            TimeSlotSheet(slot: defaultDraft, allowsRepeat: true,
                          otherSlots: listingSlots.map { SlotDraft(start: $0.startDate, end: $0.endDate, capacity: $0.capacity) }) { draft, repeatWeekly in
                Task { await add(draft, repeatWeekly: repeatWeekly) }
            }
        }
    }

    /// Suggests 10:00, or one hour after the day's last session, never a time that has passed.
    private var defaultDraft: SlotDraft {
        SlotDraft.suggested(on: selectedDay,
                            after: daySlots.map { SlotDraft(start: $0.startDate, end: $0.endDate, capacity: $0.capacity) },
                            capacity: listing?.maxGroupSize ?? 8)
    }

    private func add(_ draft: SlotDraft, repeatWeekly: Bool) async {
        guard let listing else { return }
        do {
            try await store.addSlot(draft, to: listing, repeatWeekly: repeatWeekly)
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't add the slot. \(error.localizedDescription)"
        }
    }

    private func delete(_ slot: ListingSlot) async {
        do {
            try await store.deleteSlot(slot)
        } catch {
            errorMessage = "Couldn't remove the slot. \(error.localizedDescription)"
        }
    }
}
