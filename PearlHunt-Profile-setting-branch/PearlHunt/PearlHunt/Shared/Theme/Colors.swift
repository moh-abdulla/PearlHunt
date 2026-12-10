import SwiftUI
import UIKit

// PearlHunt brand colors, matching the Figma design system.
// Every color has a light and a dark version, so Dark Mode works automatically.
// Use them like: .foregroundStyle(Color.phInk) or .background(Color.phSurface)

extension Color {
    static let phBrand        = Color(light: 0xC8102E, dark: 0xF0455E)   // Pearl red
    static let phBrandPressed = Color(light: 0x9E0B22, dark: 0xC8102E)
    static let phBrandTint    = Color(light: 0xFBE8EB, dark: 0x3B1A20)

    static let phInk          = Color(light: 0x1E1A18, dark: 0xF6F1EB)   // main text
    static let phInk2         = Color(light: 0x5E5550, dark: 0xBDB4AE)   // secondary text
    static let phInk3         = Color(light: 0x8A817C, dark: 0x8C837E)   // hints, placeholders

    static let phBackground   = Color(light: 0xFBF7F1, dark: 0x121010)   // cream page background
    static let phSurface      = Color(light: 0xFFFFFF, dark: 0x1E1B19)   // cards, fields
    static let phSand         = Color(light: 0xF3EBDF, dark: 0x2A2623)   // soft fills
    static let phLine         = Color(light: 0xE7DED2, dark: 0x3A3430)   // borders, dividers

    static let phSuccess      = Color(light: 0x1E7A4C, dark: 0x55C890)
    static let phSuccessTint  = Color(light: 0xE3F3EA, dark: 0x163424)
    static let phWarning      = Color(light: 0x8A5300, dark: 0xF2B457)
    static let phWarningTint  = Color(light: 0xFCEFD9, dark: 0x3A2A12)
    static let phTeal         = Color(light: 0x0E6E6B, dark: 0x5BC9C3)
    static let phTealTint     = Color(light: 0xDDF0EE, dark: 0x12302E)
    static let phStar         = Color(light: 0xE0A100, dark: 0xF5C542)
}

extension Color {
    /// A color from a hex number, e.g. Color(hex: 0xC8102E).
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }

    /// A color that switches automatically between Light and Dark Mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}
