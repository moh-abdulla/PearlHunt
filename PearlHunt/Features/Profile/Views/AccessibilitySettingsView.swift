import SwiftUI

/// Prototype: Accessibility_Hadi_202402220
/// Text size and reduce motion for the whole app (saved on this phone, applied straight away).
struct AccessibilitySettingsView: View {
    @Environment(ThemeManager.self) private var themeManager

    var body: some View {
        @Bindable var theme = themeManager

        Form {
            Section("Text size") {
                Toggle("Use iPhone text size", isOn: $theme.usesSystemTextSize)
                    .tint(Color.phBrand)

                if !theme.usesSystemTextSize {
                    HStack(spacing: 12) {
                        Text("A").font(.system(size: 13))
                        Slider(
                            value: Binding(
                                get: { Double(theme.textSizeStep) },
                                set: { theme.textSizeStep = Int($0.rounded()) }
                            ),
                            in: 0...Double(ThemeManager.textSizes.count - 1),
                            step: 1
                        )
                        .tint(Color.phBrand)
                        .accessibilityLabel("Text size")
                        .accessibilityValue(sizeName(theme.textSizeStep))
                        Text("A").font(.system(size: 24, weight: .semibold))
                    }
                    .frame(minHeight: 44)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("PREVIEW")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("Pottery for Beginners starts at 13:00 in A'Ali.")
                        .font(.headline)
                }
                .padding(.vertical, 6)
                // Show the preview at the chosen size even before it's applied everywhere.
                .dynamicTypeSize(theme.dynamicTypeSize ?? .large)
            }

            Section {
                Toggle(isOn: $theme.reduceMotion) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Reduce motion")
                        Text("Fewer animations, such as badge celebrations")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .tint(Color.phBrand)
            } header: {
                Text("Motion")
            } footer: {
                Text("These settings are saved on this iPhone.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Accessibility")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func sizeName(_ step: Int) -> String {
        ["Small", "Medium", "Default", "Large", "Extra large", "Largest"][min(max(step, 0), 5)]
    }
}

/// Applies the Accessibility choices to everything below it (used once, in PearlHuntApp).
struct AppAccessibilityModifier: ViewModifier {
    let themeManager: ThemeManager

    func body(content: Content) -> some View {
        // Always the same modifier (a range), so switching doesn't rebuild the app and lose your place.
        // The full range = follow the iPhone's own text size.
        let range: ClosedRange<DynamicTypeSize> = themeManager.dynamicTypeSize.map { $0...$0 }
            ?? DynamicTypeSize.xSmall...DynamicTypeSize.accessibility5
        content
            .dynamicTypeSize(range)
            .transaction { transaction in
            if themeManager.reduceMotion { transaction.disablesAnimations = true }
        }
    }
}
