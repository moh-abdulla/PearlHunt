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
                    .frame(width: 32, height: 32)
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
    let onSave: (SlotDraft) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var slot: SlotDraft
    @State private var spotsText: String

    init(slot: SlotDraft, title: String = "Add time slot", buttonTitle: String = "Add slot",
         onSave: @escaping (SlotDraft) -> Void) {
        self.title = title
        self.buttonTitle = buttonTitle
        self.onSave = onSave
        _slot = State(initialValue: slot)
        _spotsText = State(initialValue: "\(slot.capacity)")
    }

    private var spots: Int? { Int(spotsText) }
    private var isValid: Bool { slot.end > slot.start && (spots ?? 0) > 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: PHSpacing.m) {
            Text(title)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)

            HStack(spacing: PHSpacing.s) {
                timeField("Starts", selection: $slot.start)
                timeField("Ends", selection: $slot.end)
            }

            if slot.end <= slot.start {
                Label("The end time must be after the start.", systemImage: "exclamationmark.triangle")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phBrand)
            }

            PHTextField("Spots", text: $spotsText, systemImage: "person.2", prompt: "8", keyboard: .numberPad)

            PHButton(buttonTitle) {
                slot.capacity = spots ?? slot.capacity
                onSave(slot)
                dismiss()
            }
            .disabled(!isValid)
        }
        .padding(PHSpacing.l)
        .presentationDetents([.height(400)])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phSurface)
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
