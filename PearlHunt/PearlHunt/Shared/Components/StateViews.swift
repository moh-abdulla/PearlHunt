import SwiftUI

/// Centered message for empty lists, e.g. "No bookings yet".
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: PHSpacing.s) {
            Image(systemName: systemImage)
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.phBrand)
                .frame(width: 72, height: 72)
                .background(Color.phBrandTint, in: Circle())
            Text(title)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
                .multilineTextAlignment(.center)
            Text(message)
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(.center)
            if let actionTitle, let action {
                PHButton(actionTitle, kind: .secondary, action: action)
                    .frame(maxWidth: 240)
                    .padding(.top, PHSpacing.xs)
            }
        }
        .padding(PHSpacing.xl)
        .frame(maxWidth: .infinity)
    }
}

/// Inline error or info message box.
struct MessageBanner: View {
    enum Style { case error, info, success }

    let text: String
    var style: Style = .error

    private var colors: (fg: Color, bg: Color, icon: String) {
        switch style {
        case .error: (Color.phBrand, Color.phBrandTint, "exclamationmark.triangle.fill")
        case .info: (Color.phTeal, Color.phTealTint, "info.circle.fill")
        case .success: (Color.phSuccess, Color.phSuccessTint, "checkmark.circle.fill")
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: colors.icon)
                .foregroundStyle(colors.fg)
            Text(text)
                .font(.phSubhead)
                .foregroundStyle(Color.phInk)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(14)
        .background(colors.bg, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A rounded checkbox with a label, used for "I agree to the Terms".
struct PHCheckbox<Label: View>: View {
    @Binding var isOn: Bool
    var hasError = false
    @ViewBuilder let label: () -> Label

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(alignment: .top, spacing: 12) {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(isOn ? Color.phBrand : Color.phSurface)
                    .frame(width: 24, height: 24)
                    .overlay {
                        if isOn {
                            Image(systemName: "checkmark")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                        } else {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .strokeBorder(hasError ? Color.phBrand : Color.phInk3, lineWidth: 1.5)
                        }
                    }
                label()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.15), value: isOn)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var agreed = false
    VStack(spacing: 20) {
        MessageBanner(text: "Incorrect email or password. Please try again.")
        MessageBanner(text: "Reset link sent to sara@email.com", style: .success)
        PHCheckbox(isOn: $agreed) { Text("I agree to the Terms of Use").font(.phSubhead) }
        EmptyStateView(systemImage: "ticket", title: "No bookings yet", message: "Activities you book will show up here.", actionTitle: "Browse activities") {}
    }
    .padding()
    .phScreenBackground()
}
