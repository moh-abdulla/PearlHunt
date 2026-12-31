import SwiftUI

/// One time slot row: "🕑 10:00 – 12:00   Capacity [8]  ×". Tapping the row edits it.
struct SlotDraftRow: View {
    let slot: SlotDraft
    let onEdit: () -> Void
    let onRemove: () -> Void

    var body: some View {
        HStack(spacing: PHSpacing.s) {
            Button(action: onEdit) {
                HStack(spacing: PHSpacing.s) {
                    Image(systemName: "clock")
                        .foregroundStyle(Color.phInk2)
                    Text(ProviderDateFormat.timeRange(slot.start, slot.end))
                        .font(.phBody)
                        .foregroundStyle(Color.phInk)
                    Spacer()
                    Text("Capacity")
                        .font(.phCaption)
                        .foregroundStyle(Color.phInk2)
                    Text("\(slot.capacity)")
                        .font(.phHeadline)
                        .foregroundStyle(Color.phInk)
                        .frame(minWidth: 36, minHeight: 32)
                        .background(Color.phSand, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(ProviderDateFormat.timeRange(slot.start, slot.end)), capacity \(slot.capacity)")
            .accessibilityHint("Edit this time slot")

            Button(action: onRemove) {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color.phInk2)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove slot")
        }
        .phCard(padding: PHSpacing.s)
    }
}

/// The bottom sheet for adding or editing a time slot: start, end and number of spots.
struct TimeSlotSheet: View {
    let title: String
    let buttonTitle: String
    /// Shows the "Repeat every Saturday" switch (used when adding slots to a live listing).
    let allowsRepeat: Bool
    /// The listing's other sessions, so a new or edited one can't overlap them.
    let otherSlots: [SlotDraft]
    let onSave: (SlotDraft, _ repeatWeekly: Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var slot: SlotDraft
    @State private var spotsText: String
    @State private var repeatWeekly = false

    init(slot: SlotDraft, title: String = "Add time slot", buttonTitle: String = "Add slot",
         allowsRepeat: Bool = false, otherSlots: [SlotDraft] = [],
         onSave: @escaping (SlotDraft, _ repeatWeekly: Bool) -> Void) {
        self.title = title
        self.buttonTitle = buttonTitle
        self.allowsRepeat = allowsRepeat
        self.otherSlots = otherSlots.filter { $0.id != slot.id }
        self.onSave = onSave
        _slot = State(initialValue: slot)
        _spotsText = State(initialValue: "\(slot.capacity)")
    }

    private var spots: Int? { Int(spotsText) }
    private var isValid: Bool { problem == nil && (spots ?? 0) > 0 }

    /// Why this slot can't be saved: it ends before it starts, has already started, or overlaps
    /// another session of the same listing.
    private var problem: String? {
        if slot.end <= slot.start { return "The end time must be after the start." }
        if slot.start <= .now { return "This time has already passed. Pick a later time." }
        if let clash = otherSlots.first(where: { $0.start < slot.end && slot.start < $0.end }) {
            return "Overlaps the \(ProviderDateFormat.timeRange(clash.start, clash.end)) session."
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            Text(title)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)

            HStack(spacing: PHSpacing.s) {
                timeField("Starts", selection: $slot.start)
                timeField("Ends", selection: $slot.end)
            }

            if let problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phBrand)
            }

            PHTextField("Spots", text: $spotsText, systemImage: "person.2", prompt: "8", keyboard: .numberPad)

            if allowsRepeat {
                Toggle("Repeat every \(weekdayName)", isOn: $repeatWeekly)
                    .font(.phHeadline)
                    .foregroundStyle(Color.phInk)
                    .tint(Color.phBrand)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    .background(Color.phBackground, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
            }

            PHButton(buttonTitle) {
                slot.capacity = spots ?? slot.capacity
                onSave(slot, repeatWeekly)
                dismiss()
            }
            .disabled(!isValid)
        }
        .padding(PHSpacing.l)
        .presentationDetents([.height(allowsRepeat ? 470 : 400)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phSurface)
    }

    /// "Saturday" for a slot that starts on a Saturday.
    private var weekdayName: String {
        slot.start.formatted(.dateTime.weekday(.wide).locale(Locale(identifier: "en_GB")))
    }

    private func timeField(_ label: String, selection: Binding<Date>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
            HStack(spacing: PHSpacing.xs) {
                Image(systemName: "clock")
                    .foregroundStyle(Color.phInk2)
                DatePicker(label, selection: selection, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .environment(\.locale, Locale(identifier: "en_GB"))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 52)
            .background(Color.phBackground, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
        }
        .frame(maxWidth: .infinity)
    }
}
