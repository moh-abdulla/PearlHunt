import SwiftUI

/// A small rounded status label, e.g. "Confirmed", "Pending", "Free".
struct TagView: View {
    enum Tone {
        case neutral, brand, success, pending, danger, info

        var foreground: Color {
            switch self {
            case .neutral: .phInk2
            case .brand: .white
            case .success: .phSuccess
            case .pending: .phWarning
            case .danger: .phBrand
            case .info: .phTeal
            }
        }

        var background: Color {
            switch self {
            case .neutral: .phSand
            case .brand: .phBrand
            case .success: .phSuccessTint
            case .pending: .phWarningTint
            case .danger: .phBrandTint
            case .info: .phTealTint
            }
        }
    }

    let text: String
    var tone: Tone = .neutral

    init(_ text: String, tone: Tone = .neutral) {
        self.text = text
        self.tone = tone
    }

    var body: some View {
        Text(text)
            .font(.phCaption)
            .foregroundStyle(tone.foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(tone.background, in: Capsule())
    }
}

#Preview {
    HStack {
        TagView("Pottery")
        TagView("Confirmed", tone: .success)
        TagView("Pending", tone: .pending)
        TagView("Rejected", tone: .danger)
        TagView("Free", tone: .info)
    }
    .padding()
}
