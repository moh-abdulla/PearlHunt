import SwiftUI

// the cancellation policy as coloured steps, ex:
// -Full refund      Until today, 13:05
// -50% refund       Until Fri 2 Jan, 14:00
// -No refund        From Fri 2 Jan, 14:00
struct CancellationPolicyView: View {
    let steps: [CancellationPolicy.Step]
    var title = "If you cancel"
    var note: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).phOverline()

            ForEach(steps) { step in
                HStack(spacing: PHSpacing.xs) {
                    Circle()
                        .fill(color(for: step.outcome))
                        .frame(width: 8, height: 8)
                    Text(step.title)
                        .font(.phCallout)
                        .foregroundStyle(Color.phInk)
                    Spacer(minLength: PHSpacing.xs)
                    Text(step.when)
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }

            if let note {
                Text(note)
                    .font(.phCaption)
                    .foregroundStyle(Color.phInk3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func color(for outcome: CancellationPolicy.Outcome) -> Color {
        switch outcome {
        case .fullRefund: .phSuccess
        case .partialRefund: .phWarning
        case .notAllowed: .phBrand
        }
    }
}
