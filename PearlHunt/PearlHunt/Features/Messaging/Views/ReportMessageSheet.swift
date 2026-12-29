import SwiftUI

/// Prototype: ReportMessage_Hadi_202402220
/// Pick a reason, optionally block the sender, and submit.
struct ReportMessageSheet: View {
    let message: ChatMessage
    /// (reason, details written for "Something else", alsoBlock)
    let onSubmit: (MessageReportReason, String?, Bool) async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var reason: MessageReportReason = .spam
    @State private var alsoBlock = true
    @State private var details = ""
    @FocusState private var detailsFocused: Bool

    private let detailsLimit = 300
    private var trimmedDetails: String { details.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// "Something else" needs a written reason before it can be sent.
    private var needsDetails: Bool { reason == .other }
    private var canSubmit: Bool { !needsDetails || !trimmedDetails.isEmpty }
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

            // "Something else" → tell us what's wrong
            if needsDetails {
                VStack(alignment: .leading, spacing: 4) {
                    TextField("Tell us what's wrong", text: $details, axis: .vertical)
                        .font(.subheadline)
                        .lineLimit(3...5)
                        .focused($detailsFocused)
                        .padding(12)
                        .background(Color(UIColor.secondarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(trimmedDetails.isEmpty ? Color.phBrand.opacity(0.6) : Color.secondary.opacity(0.2),
                                        lineWidth: 1)
                        )
                        .onChange(of: details) { _, value in
                            if value.count > detailsLimit { details = String(value.prefix(detailsLimit)) }
                        }
                        .accessibilityLabel("Reason")
                        .accessibilityHint("Required when you choose Something else")
                    HStack {
                        if trimmedDetails.isEmpty {
                            Text("Please describe the problem.")
                                .foregroundStyle(Color.phBrand)
                        }
                        Spacer()
                        Text("\(details.count) / \(detailsLimit)")
                            .foregroundStyle(.secondary)
                    }
                    .font(.caption)
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
                .onAppear { detailsFocused = true }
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
                    await onSubmit(reason, needsDetails ? trimmedDetails : nil, alsoBlock)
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
            .disabled(isSubmitting || !canSubmit)
            .opacity(canSubmit ? 1 : 0.5)
        }
        .animation(.easeInOut(duration: 0.2), value: needsDetails)
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
        // Full height while typing a reason, so the keyboard doesn't squash the sheet.
        .presentationDetents(needsDetails ? [.large] : [.height(520), .large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Color.phBackground)
    }
}
