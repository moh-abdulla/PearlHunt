import SwiftUI

/// Step 3 · Dates & time slots: tap days on the calendar to make them bookable,
/// then give the selected day one or more time slots with a capacity.
struct ListingDatesStep: View {
    @Bindable var model: NewListingViewModel
    @State private var month = Date.now
    @State private var editingSlot: SlotDraft?
    @State private var isAddingSlot = false

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            StepHeading(step: 3, title: "Dates & time slots")

            MonthCalendarView(month: $month, selectedDays: model.selectedDays,
                              currentDay: model.selectedDay) { day in
                withAnimation(.snappy) { model.toggleDay(day) }
            }

            if let day = model.selectedDay {
                Text(ProviderDateFormat.dayHeading(day)).phOverline()

                ForEach(model.slotsForSelectedDay) { slot in
                    SlotDraftRow(slot: slot) {
                        editingSlot = slot
                    } onRemove: {
                        withAnimation(.snappy) { model.removeSlot(slot) }
                    }
                }

                if model.slotsForSelectedDay.isEmpty {
                    Text("No sessions on this day yet.")
                        .font(.phSubhead)
                        .foregroundStyle(Color.phInk2)
                }

                PHButton("+ Add time slot", kind: .secondary) { isAddingSlot = true }

                if let problem = model.datesProblem {
                    Label(problem, systemImage: "exclamationmark.triangle")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
            } else {
                Text("Tap the days your activity runs. Tap a highlighted day again to remove it.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
            }
        }
        .sheet(isPresented: $isAddingSlot) {
            TimeSlotSheet(slot: model.suggestedSlot(), otherSlots: model.allSlots) { slot, _ in model.addSlot(slot) }
        }
        .sheet(item: $editingSlot) { slot in
            TimeSlotSheet(slot: slot, title: "Edit time slot", buttonTitle: "Save slot",
                          otherSlots: model.allSlots) { slot, _ in model.updateSlot(slot) }
        }
    }
}

/// Step 4 · Submit: confirms the listing was sent to the admin queue and is now Pending.
struct ListingSubmittedStep: View {
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            StepHeading(step: 4, title: "Submit")

            VStack(spacing: PHSpacing.s) {
                Image(systemName: "clock")
                    .font(.system(size: 40, weight: .semibold))
                    .foregroundStyle(Color.phWarning)
                    .frame(width: 112, height: 112)
                    .background(Color.phWarningTint, in: Circle())
                    .padding(.bottom, PHSpacing.xs)

                Text("Sent for review")
                    .font(.phTitle1)
                    .foregroundStyle(Color.phInk)

                TagView("Pending", tone: .pending)

                Text("An admin will check “\(title)”. We'll notify you when it's approved or if changes are needed.")
                    .font(.phSubhead)
                    .foregroundStyle(Color.phInk2)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 100)
        }
    }
}
