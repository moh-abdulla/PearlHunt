import SwiftUI

/// A person row used in "New message" and "New group".
struct ContactRow<Accessory: View>: View {
    let contact: ChatContact
    @ViewBuilder var accessory: Accessory

    var body: some View {
        HStack(spacing: 12) {
            ChatAvatar(name: contact.name, seed: contact.id, photoURL: contact.photoURL, size: 36)
            Text(contact.name)
                .font(.subheadline)
                .foregroundStyle(Color.primary)
            Spacer()
            accessory
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}

/// White rounded card with a thin border, like the prototype's grouped lists.
struct ChatCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(Color(UIColor.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
            )
    }
}

/// Small caps section title, e.g. "PEOPLE".
struct ChatSectionHeader: View {
    let title: String

    var body: some View {
        Text(title.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.leading, 4)
    }
}
