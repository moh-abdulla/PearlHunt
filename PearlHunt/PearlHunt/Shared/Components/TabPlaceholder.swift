import SwiftUI

/// A temporary screen for a tab that hasn't been built yet.
struct TabPlaceholder: View {
    let title: String
    let systemImage: String

    var body: some View {
        NavigationStack {
            PlaceholderContent(systemImage: systemImage)
                .navigationTitle(title)
        }
    }
}

/// The placeholder content on its own, for use inside another screen.
/// Also shows who is signed in and a Log out button, so the app can be tested.
struct PlaceholderContent: View {
    let systemImage: String

    @Environment(SessionStore.self) private var session

    var body: some View {
        VStack(spacing: PHSpacing.l) {
            Spacer()
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(Color.phBrand)
                .frame(width: 84, height: 84)
                .background(Color.phBrandTint, in: Circle())
            Text("Coming soon")
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
            Spacer()
            if let user = session.currentUser {
                VStack(spacing: PHSpacing.s) {
                    Text("Signed in as \(user.email) · \(user.role.displayName)")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phInk2)
                        .multilineTextAlignment(.center)
                    PHButton("Log out", kind: .secondary) { session.signOut() }
                }
            }
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: .infinity)
        .phScreenBackground()
    }
}

#Preview {
    TabPlaceholder(title: "Discover", systemImage: "safari")
        .environment(SessionStore())
}
