import SwiftUI
import UIKit
import Observation

/// F5 · Appearance — the app's theme: "Light", "Dark" or "System".
/// Saved on the phone and applied to the whole app straight away (no restart needed).
@MainActor
@Observable
final class ThemeManager {
    private static let storageKey = "appTheme"

    /// "Light", "Dark" or "System". Changing it saves it and updates the app immediately.
    var appTheme: String {
        didSet {
            UserDefaults.standard.set(appTheme, forKey: Self.storageKey)
            apply()
        }
    }

    // MARK: Accessibility (F5 · Settings → Accessibility)

    /// Follow the phone's text size (Settings → Display & Brightness → Text Size).
    var usesSystemTextSize: Bool {
        didSet { UserDefaults.standard.set(usesSystemTextSize, forKey: "a11yUsesSystemTextSize") }
    }

    /// 0 … 5 when not following the phone: Small → Extra extra extra large.
    var textSizeStep: Int {
        didSet { UserDefaults.standard.set(textSizeStep, forKey: "a11yTextSizeStep") }
    }

    /// Fewer animations across the app (e.g. badge celebrations, screen transitions).
    var reduceMotion: Bool {
        didSet { UserDefaults.standard.set(reduceMotion, forKey: "a11yReduceMotion") }
    }

    static let textSizes: [DynamicTypeSize] = [.small, .medium, .large, .xLarge, .xxLarge, .xxxLarge]

    /// nil = leave it to the phone's setting.
    var dynamicTypeSize: DynamicTypeSize? {
        usesSystemTextSize ? nil : Self.textSizes[min(max(textSizeStep, 0), Self.textSizes.count - 1)]
    }

    init() {
        let defaults = UserDefaults.standard
        appTheme = defaults.string(forKey: Self.storageKey) ?? "System"
        usesSystemTextSize = defaults.object(forKey: "a11yUsesSystemTextSize") as? Bool ?? true
        textSizeStep = defaults.object(forKey: "a11yTextSizeStep") as? Int ?? 2
        reduceMotion = defaults.bool(forKey: "a11yReduceMotion")
    }

    var preferredColorScheme: ColorScheme? {
        switch appTheme {
        case "Light": .light
        case "Dark": .dark
        default: nil        // follows the phone's setting
        }
    }

    private var interfaceStyle: UIUserInterfaceStyle {
        switch appTheme {
        case "Light": .light
        case "Dark": .dark
        default: .unspecified
        }
    }

    /// Sets the theme on every window of the app, so screens, sheets and alerts all change at once.
    /// (SwiftUI's `.preferredColorScheme` often doesn't switch back to "System" until the app
    /// restarts, so we set the window's style directly instead.)
    func apply() {
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                window.overrideUserInterfaceStyle = interfaceStyle
            }
        }
    }
}
