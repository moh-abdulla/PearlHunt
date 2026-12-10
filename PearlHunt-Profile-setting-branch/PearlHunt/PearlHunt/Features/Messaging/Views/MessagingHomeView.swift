import SwiftUI

/// F6 · In-App Messaging & Group Chats — Hadi Abbas
/// Starting screen for this feature. Replace the placeholder with your real screen.
struct MessagingHomeView: View {
    var body: some View {
        TabPlaceholder(title: "Messages", systemImage: "bubble.left.and.bubble.right")
    }
}

#Preview {
    MessagingHomeView()
        .environment(SessionStore())
}
