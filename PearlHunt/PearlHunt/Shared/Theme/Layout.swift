import SwiftUI

/// Spacing scale. Use these instead of random numbers so screens line up.
enum PHSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let s: CGFloat = 12
    static let m: CGFloat = 16
    static let l: CGFloat = 20     // standard screen side padding
    static let xl: CGFloat = 28
    static let xxl: CGFloat = 40
}

/// Corner radius scale.
enum PHRadius {
    static let s: CGFloat = 10
    static let m: CGFloat = 14     // fields, buttons
    static let l: CGFloat = 20     // cards
    static let xl: CGFloat = 28    // sheets
}

extension View {
    /// The standard PearlHunt card: white surface, rounded corners, hairline border, soft shadow.
    func phCard(padding: CGFloat = PHSpacing.m) -> some View {
        self
            .padding(padding)
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PHRadius.l, style: .continuous)
                    .strokeBorder(Color.phLine, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
    }

    /// Cream page background that fills behind the safe areas.
    func phScreenBackground() -> some View {
        self.background(Color.phBackground.ignoresSafeArea())
    }

    /// iPad: shows the screen as a centred column at a comfortable width with slightly larger text,
    /// instead of stretching an iPhone layout across the whole display (labels on one edge,
    /// buttons on the other). Does nothing on iPhone.
    func phAdaptiveWidth(_ maxWidth: CGFloat = PHLayout.readableWidth) -> some View {
        modifier(PHAdaptiveWidth(maxWidth: maxWidth))
    }
}

enum PHLayout {
    /// Widest a screen's content gets on iPad.
    static let readableWidth: CGFloat = 760
}

private struct PHAdaptiveWidth: ViewModifier {
    let maxWidth: CGFloat
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        if sizeClass == .regular {
            content
                // Text starts a step larger on the bigger screen but still follows the user's setting.
                .dynamicTypeSize(.xLarge ... .accessibility5)
                // Bigger icons and controls (toolbar buttons, segmented pickers) for fingers on a big screen.
                .imageScale(.large)
                .controlSize(.large)
                // Lists use the app background too, so the column doesn't show as a stripe.
                .scrollContentBackground(.hidden)
                .frame(maxWidth: maxWidth)
                .frame(maxWidth: .infinity)
                .background(Color.phBackground.ignoresSafeArea())
        } else {
            content
        }
    }
}
