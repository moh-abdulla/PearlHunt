import SwiftUI

/// The standard full-width PearlHunt button.
///
///     PHButton("Book now") { ... }
///     PHButton("Log in", kind: .secondary) { ... }
///     PHButton("Saving…", isLoading: true) { ... }
struct PHButton: View {
    enum Kind {
        case primary     // pearl red, the main action on a screen
        case secondary   // outlined
        case dark        // ink fill, for strong secondary actions
        case ghost       // text only, e.g. "Not now"
    }

    let title: String
    var kind: Kind = .primary
    var systemImage: String? = nil
    var isLoading = false
    let action: () -> Void

    init(_ title: String, kind: Kind = .primary, systemImage: String? = nil, isLoading: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.kind = kind
        self.systemImage = systemImage
        self.isLoading = isLoading
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                HStack(spacing: PHSpacing.xs) {
                    if let systemImage { Image(systemName: systemImage) }
                    Text(title)
                }
                .opacity(isLoading ? 0 : 1)

                if isLoading {
                    ProgressView()
                        .tint(kind == .primary || kind == .dark ? .white : .phInk)
                }
            }
            .font(.phButton)
            .frame(maxWidth: .infinity, minHeight: 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(PHButtonStyle(kind: kind))
        .disabled(isLoading)
        .accessibilityLabel(isLoading ? "\(title), loading" : title)
    }
}

struct PHButtonStyle: ButtonStyle {
    let kind: PHButton.Kind
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
        configuration.label
            .foregroundStyle(foreground)
            .background(background(pressed: configuration.isPressed), in: shape)
            .overlay {
                if kind == .secondary {
                    shape.strokeBorder(Color.phInk, lineWidth: 1.5)
                }
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(isEnabled ? 1 : 0.45)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
            .sensoryFeedback(.impact(weight: .light), trigger: configuration.isPressed) { _, pressed in pressed }
    }

    private var foreground: Color {
        switch kind {
        case .primary, .dark: .white
        case .secondary: .phInk
        case .ghost: .phBrand
        }
    }

    private func background(pressed: Bool) -> Color {
        switch kind {
        case .primary: pressed ? .phBrandPressed : .phBrand
        case .dark: pressed ? .phInk2 : .phInk
        case .secondary: pressed ? .phSand : .phSurface
        case .ghost: pressed ? .phBrandTint : .clear
        }
    }
}

#Preview {
    VStack(spacing: 12) {
        PHButton("Book now") {}
        PHButton("Log in", kind: .secondary) {}
        PHButton("Message provider", kind: .dark, systemImage: "bubble.left") {}
        PHButton("Not now", kind: .ghost) {}
        PHButton("Saving", isLoading: true) {}
        PHButton("Disabled") {}.disabled(true)
    }
    .padding()
    .phScreenBackground()
}
