import SwiftUI
import FirebaseFirestore

/// Round avatar like the prototype: pastel circle with coloured initials,
/// a pink circle with a people icon for groups, or the user's / group's photo if there is one.
/// If no photo is passed in, it looks up the person's profile photo by their uid (`seed`),
/// so photos also show in the chat list, chat header and Group info.
struct ChatAvatar: View {
    let name: String
    let seed: String
    var isGroup: Bool = false
    var photoURL: String? = nil
    var size: CGFloat = 40

    /// The photo passed in, or the one found on the person's profile.
    private var shownPhotoURL: String? {
        if let photoURL, !photoURL.isEmpty { return photoURL }
        return isGroup ? nil : UserPhotoCache.shared.urls[seed]
    }

    var body: some View {
        ZStack {
            Circle().fill(palette.background)

            if let shownPhotoURL, let url = URL(string: shownPhotoURL) {
                // A person's photo, or a group photo set in Group info.
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    if isGroup { groupIcon } else { initialsText }
                }
                .clipShape(Circle())
            } else if isGroup {
                groupIcon
            } else {
                initialsText
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
        .task(id: seed) {
            if !isGroup && (photoURL ?? "").isEmpty {
                await UserPhotoCache.shared.load(seed)
            }
        }
    }

    private var groupIcon: some View {
        Image(systemName: "person.2")
            .font(.system(size: size * 0.4, weight: .medium))
            .foregroundStyle(Color.phBrand)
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

/// Remembers people's profile photos (read once from `users/{uid}`) so every avatar can show them
/// without reading the profile again.
@MainActor @Observable
final class UserPhotoCache {
    static let shared = UserPhotoCache()

    /// uid → photo URL (only people who have a photo).
    private(set) var urls: [String: String] = [:]
    @ObservationIgnored private var looked: Set<String> = []

    func load(_ uid: String) async {
        // Skip empty or invalid ids, and people already looked up.
        guard !uid.isEmpty, !uid.contains("/"), !looked.contains(uid) else { return }
        looked.insert(uid)
        let snapshot = try? await Firestore.firestore()
            .collection(FirestoreCollections.users).document(uid).getDocument()
        guard let snapshot, snapshot.exists else {
            looked.remove(uid)        // couldn't read it (e.g. offline) — try again next time
            return
        }
        if let url = snapshot.data()?["photoURL"] as? String, !url.isEmpty {
            urls[uid] = url
        }
    }

    /// Call after someone changes their own photo, so it updates everywhere.
    func set(_ url: String?, for uid: String) {
        urls[uid] = url
        looked.insert(uid)
    }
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
