import SwiftUI

/// F6 · In-App Messaging & Group Chats — Hadi Abbas
/// Starting screen for this feature (the Host "Messages" tab).
///
/// For Explorers, the prototype puts messages inside Community → "Feed | Messages" (F8, Ali).
/// Ali can show `MessagesListView()` there directly — it doesn't need its own NavigationStack,
/// because it uses the one his screen already has.
struct MessagingHomeView: View {
    var body: some View {
        NavigationStack {
            MessagesListView()
                .navigationTitle("Messages")
        }
    }
}

#Preview {
    MessagingHomeView()
        .environment(SessionStore())
}
