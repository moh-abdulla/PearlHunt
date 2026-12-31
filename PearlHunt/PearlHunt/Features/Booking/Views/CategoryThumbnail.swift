
import SwiftUI

// will be used by both booking and hobby log cards
struct CategoryThumbnail: View {
    let category: String
    var size: CGFloat = 56

    var body: some View {
        let style = Self.style(for: category)

        RoundedRectangle(cornerRadius: size * 0.22, style: .continuous)
            .fill(LinearGradient(colors: [Color(hex: style.top), Color(hex: style.bottom)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: style.symbol)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(Color(hex: style.ink))
            }
            .accessibilityHidden(true)
    }

    static func style(for category: String) -> (symbol: String, top: UInt32, bottom: UInt32, ink: UInt32) {
        // the app's own categories look the same as on the listings, so painting and calligraphy get their own icons
        if let known = ActivityCategory(rawValue: category) {
            return (known.symbol, known.palette.top, known.palette.bottom, known.palette.ink)
        }
        let name = category.lowercased()
        if name.contains("pottery") {
            return ("cup.and.saucer.fill", 0xF3D9C7, 0xE2A988, 0x8C4A2F)
        }
        if name.contains("water") || name.contains("kayak") || name.contains("div") {
            return ("water.waves", 0xD3ECE9, 0x86C5BE, 0x1F6F6B)
        }
        if name.contains("cook") || name.contains("food") {
            return ("fork.knife", 0xFBE6BF, 0xF0B65E, 0x8A4F00)
        }
        if name.contains("art") || name.contains("craft") {
            return ("paintbrush.pointed.fill", 0xE6DFF5, 0xB5A6E2, 0x4B3C8C)
        }
        if name.contains("camp") || name.contains("outdoor") {
            return ("tent.fill", 0xDFEBD3, 0xA6C78B, 0x3F6B2A)
        }
        return ("sparkles", 0xFBE8EB, 0xF0B7C1, 0x9E0B22)
    }
}

#Preview {
    HStack {
        CategoryThumbnail(category: "Pottery")
        CategoryThumbnail(category: "Water sports")
        CategoryThumbnail(category: "Cooking")
        CategoryThumbnail(category: "Arts & crafts")
    }
    .padding()
}
