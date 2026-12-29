import SwiftUI

/// Activity photo, or a soft teal placeholder when the activity has no photo yet.
struct ChatActivityImage: View {
    let activity: ChatActivity

    var body: some View {
        if let url = activity.photoURL {
            ChatRemoteImage(urlString: CloudinaryURL.thumbnail(url))
        } else {
            ZStack {
                LinearGradient(colors: [Color(red: 0.62, green: 0.84, blue: 0.82),
                                        Color(red: 0.47, green: 0.74, blue: 0.74)],
                               startPoint: .top, endPoint: .bottom)
                Image(systemName: "figure.outdoor.cycle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(12)
                    .background(Color.white.opacity(0.25), in: Circle())
            }
        }
    }
}

/// Prototype: the activity card shared into a chat with "Send to…".
struct ChatActivityCard: View {
    let activity: ChatActivity
    var width: CGFloat = 230
    let onView: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChatActivityImage(activity: activity)
                .frame(width: width, height: 110)
                .clipped()

            VStack(alignment: .leading, spacing: 6) {
                Text(activity.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)
                Label(activity.detailLine, systemImage: "mappin.and.ellipse")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Button(action: onView) {
                    Text("View activity")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.primary.opacity(0.8), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .padding(.top, 2)
            }
            .padding(10)
        }
        .frame(width: width)
        .background(Color(UIColor.secondarySystemGroupedBackground))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Activity: \(activity.title), \(activity.detailLine)")
        .accessibilityAction(named: "View activity", onView)
    }
}

/// Prototype: the "About this activity" card pinned at the top of a provider chat.
struct ChatActivityHeaderCard: View {
    let activity: ChatActivity
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ChatActivityImage(activity: activity)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(activity.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Color.primary)
                        .lineLimit(1)
                    Label("About this activity", systemImage: "mappin.and.ellipse")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(activity.priceText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.phBrand)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(10)
            .background(Color(UIColor.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows the activity details")
    }
}

/// Prototype: the host's pinned announcement at the top of an event chat.
struct ChatAnnouncementBanner: View {
    let announcement: ChatAnnouncement
    var onUnpin: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "megaphone")
                Text("Announcement from host · pinned")
                Spacer()
                if let onUnpin {
                    Button("Unpin", action: onUnpin)
                        .font(.caption2.weight(.semibold))
                }
            }
            .font(.caption2)
            .foregroundStyle(Color(red: 0.66, green: 0.40, blue: 0.05))

            Text(announcement.text)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.primary)
                .lineLimit(3)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(red: 0.99, green: 0.93, blue: 0.82),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Announcement from host: \(announcement.text)")
    }
}

/// Simple info line, e.g. "You can message providers and hosts about their activities without being friends."
struct ChatInfoNote: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "bubble.left")
                .foregroundStyle(.secondary)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
    }
}

#Preview {
    VStack(spacing: 16) {
        ChatActivityHeaderCard(activity: ChatSamples.activity(providerId: "p", providerName: "Clay Studio")) {}
        ChatActivityCard(activity: ChatSamples.shareActivity) {}
        ChatAnnouncementBanner(announcement: ChatAnnouncement(
            messageId: "1", text: "Start time moved to 7:00 am because of the heat. Bring water!",
            senderName: "Ahmed", pinnedAt: .now)) {}
    }
    .padding()
    .background(Color.phBackground)
}
