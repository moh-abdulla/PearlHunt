import SwiftUI

/// Round avatar like the prototype: pastel circle with coloured initials,
/// a pink circle with a people icon for groups, or the user's photo if they have one.
struct ChatAvatar: View {
    let name: String
    let seed: String
    var isGroup: Bool = false
    var photoURL: String? = nil
    var size: CGFloat = 40

    var body: some View {
        ZStack {
            Circle().fill(palette.background)

            if isGroup {
                Image(systemName: "person.2")
                    .font(.system(size: size * 0.4, weight: .medium))
                    .foregroundStyle(Color.phBrand)
            } else if let photoURL, let url = URL(string: photoURL) {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    initialsText
                }
                .clipShape(Circle())
            } else {
                initialsText
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var initialsText: some View {
        Text(initials)
            .font(.system(size: size * 0.36, weight: .semibold))
            .foregroundStyle(palette.foreground)
    }

    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init).joined().uppercased()
        return letters.isEmpty ? "?" : letters
    }

    private var palette: (background: Color, foreground: Color) {
        if isGroup { return (Color.phBrand.opacity(0.1), Color.phBrand) }
        // A stable number from the seed (String.hashValue changes every launch).
        let number = seed.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return Self.palettes[number % Self.palettes.count]
    }

    private static let palettes: [(Color, Color)] = [
        (Color(red: 0.89, green: 0.95, blue: 0.92), Color(red: 0.18, green: 0.48, blue: 0.33)), // green
        (Color(red: 0.98, green: 0.94, blue: 0.85), Color(red: 0.66, green: 0.45, blue: 0.11)), // yellow
        (Color(red: 0.87, green: 0.94, blue: 0.93), Color(red: 0.18, green: 0.49, blue: 0.46)), // teal
        (Color(red: 0.98, green: 0.90, blue: 0.91), Color(red: 0.75, green: 0.13, blue: 0.22))  // pink
    ]
}

#Preview {
    HStack {
        ChatAvatar(name: "Layla Khalid", seed: "a")
        ChatAvatar(name: "Noor Ahmed", seed: "b")
        ChatAvatar(name: "Yusuf Hasan", seed: "c")
        ChatAvatar(name: "Saar Potters", seed: "d", isGroup: true)
    }
    .padding()
}
