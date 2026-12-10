import SwiftUI

struct BlockedUsersView: View {
    // Mock data for now - later you can fetch this from Firestore
    @State private var blockedUsers: [String] = ["user123", "troll_99"]
    
    var body: some View {
        Form {
            if blockedUsers.isEmpty {
                Text("You haven't blocked anyone yet.")
                    .foregroundColor(.secondary)
            } else {
                ForEach(blockedUsers, id: \.self) { user in
                    HStack {
                        Text(user)
                        Spacer()
                        Button("Unblock") {
                            blockedUsers.removeAll { $0 == user }
                        }
                        .foregroundColor(.red)
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color("AppBackground").ignoresSafeArea())
        .navigationTitle("Blocked Users")
        .navigationBarTitleDisplayMode(.inline)
    }
}
