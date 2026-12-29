import SwiftUI

/// F6 · In-App Messaging & Group Chats — Hadi Abbas
/// Starting screen for this feature. It's shown inside Community → "Feed | Messages" (F8 · Ali),
/// for Explorers and Hosts, like in the Figma prototype.
/// That screen has its own header and no navigation bar, so the list is embedded:
/// it shows its own ✏️ button and opens chats full screen.
/// (Providers open their chats from the ✉️ button on their Dashboard instead.)
struct MessagingHomeView: View {
    var body: some View {
        MessagesListView(isEmbedded: true)
    }
}

#Preview {
    MessagingHomeView()
        .environment(SessionStore())
}
