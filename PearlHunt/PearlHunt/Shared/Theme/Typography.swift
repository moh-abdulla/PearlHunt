import SwiftUI

// PearlHunt text styles. They use the rounded system font (close to Rubik in the Figma)
// and scale with the user's Dynamic Type setting.
// Use them like: Text("Hello").font(.phTitle1)

extension Font {
    static let phDisplay  = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let phTitle1   = Font.system(.title, design: .rounded, weight: .bold)
    static let phTitle2   = Font.system(.title2, design: .rounded, weight: .semibold)
    static let phHeadline = Font.system(.headline, design: .rounded, weight: .semibold)
    static let phBody     = Font.system(.body, design: .rounded)
    static let phCallout  = Font.system(.callout, design: .rounded, weight: .medium)
    static let phSubhead  = Font.system(.subheadline, design: .rounded)
    static let phFootnote = Font.system(.footnote, design: .rounded)
    static let phCaption  = Font.system(.caption, design: .rounded, weight: .medium)
    static let phButton   = Font.system(.headline, design: .rounded, weight: .semibold)
}

extension View {
    /// Small uppercase section label, e.g. "UPCOMING".
    func phOverline() -> some View {
        self.font(.system(.caption2, design: .rounded, weight: .semibold))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(Color.phInk2)
    }
}
