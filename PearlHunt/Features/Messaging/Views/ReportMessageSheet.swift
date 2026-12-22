import SwiftUI

/// Prototype: ReportMessage_Hadi_202402220
/// Pick a reason, optionally block the sender, and submit.
struct ReportMessageSheet: View {
    let message: ChatMessage
    /// (reason, alsoBlock)
    let onSubmit: (MessageReportReason, Bool) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reason: MessageReportReason = .spam
    @State private var alsoBlock = true
    @State private var isSubmitting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Report message")
                    .font(.headline)
                Text("Your report is anonymous. Admins see the message and the 5 messages around it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.top, 8)

            // The message being reported
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "quote.opening")
                    .foregroundStyle(.secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(message.senderName)
                        .font(.caption.weight(.semibold))
                    Text(message.previewText)
                        .font(.caption)
                        .lineLimit(3)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

            ChatCard {
                ForEach(Array(MessageReportReason.allCases.enumerated()), id: \.element) { index, item in
                    if index > 0 { Divider().padding(.leading, 14) }
                    Button {
                        reason = item
                    } label: {
                        HStack {
                            Text(item.rawValue)
                                .font(.subheadline)
                                .foregroundStyle(Color.primary)
                            Spacer()
                            Image(systemName: reason == item ? "largecircle.fill.circle" : "circle")
                                .font(.system(size: 20))
                                .foregroundStyle(reason == item ? Color.phBrand : Color.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(reason == item ? .isSelected : [])
                }
            }

            Button {
                alsoBlock.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: alsoBlock ? "checkmark.square.fill" : "square")
                        .font(.system(size: 20))
                        .foregroundStyle(alsoBlock ? Color.phBrand : Color.secondary)
                    Text("Also block this sender")
                        .font(.subheadline)
                        .foregroundStyle(Color.primary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(alsoBlock ? .isSelected : [])

            Spacer(minLength: 0)

            Button {
                isSubmitting = true
                Task {
                    await onSubmit(reason, alsoBlock)
                    isSubmitting = false
                    dismiss()
                }
            } label: {
                Group {
                    if isSubmitting {
                        ProgressView().tint(.white)
                    } else {
                        Text("Submit report")
                    }
                }
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.phBrand, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .disabled(isSubmitting)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        .presentationDetents([.height(520), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phBackground)
    }
}
