import SwiftUI

/// One message row: sender name (groups), the bubble or photo, and "Sending… / Sent" under my last message.
struct MessageBubble: View {
    let message: ChatMessage
    let isMine: Bool
    var showSenderName: Bool = false
    var showStatus: Bool = false
    var onPhotoTap: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
            if showSenderName {
                Text(message.senderName.split(separator: " ").first.map(String.init) ?? message.senderName)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 4)
            }

            if message.kind == .photo {
                photo
            } else {
                textBubble
            }

            if showStatus {
                HStack(spacing: 3) {
                    Image(systemName: message.isPending ? "clock" : "checkmark")
                    Text(message.isPending ? "Sending…" : "Sent")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.trailing, 4)
            }
        }
        .frame(maxWidth: 290, alignment: isMine ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var textBubble: some View {
        Text(message.text)
            .font(.subheadline)
            .foregroundStyle(isMine ? Color.white : Color.primary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                isMine ? Color.phBrand : Color(UIColor.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay {
                if !isMine {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(Color.secondary.opacity(0.2), lineWidth: 1)
                }
            }
            .opacity(message.isPending ? 0.7 : 1)
    }

    private var photo: some View {
        VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
            Button {
                onPhotoTap?()
            } label: {
                ChatRemoteImage(urlString: message.photoURL.map { CloudinaryURL.thumbnail($0) })
                    .frame(width: 220, height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)

            Text("Tap to view full screen")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 4)
        }
    }

    private var accessibilityText: String {
        let who = isMine ? "You" : message.senderName
        let what = message.kind == .photo ? "sent a photo" : message.text
        return "\(who): \(what), \(ChatTime.timeLabel(message.sentAt))"
    }
}

/// Loads a photo from a URL with a soft placeholder.
struct ChatRemoteImage: View {
    let urlString: String?
    var contentMode: ContentMode = .fill

    var body: some View {
        ZStack {
            Color.secondary.opacity(0.12)
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().aspectRatio(contentMode: contentMode)
                    } else if phase.error != nil {
                        Image(systemName: "photo")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                    } else {
                        ProgressView()
                    }
                }
            }
        }
    }
}

/// The photo I'm sending right now, with a spinner on top.
struct UploadingPhotoBubble: View {
    let image: UIImage

    var body: some View {
        Image(uiImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: 220, height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                ZStack {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color.black.opacity(0.35))
                    VStack(spacing: 6) {
                        ProgressView().tint(.white)
                        Text("Uploading…")
                            .font(.caption)
                            .foregroundStyle(.white)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityLabel("Uploading photo")
    }
}

/// The little "Today" pill between days.
struct ChatDayChip: View {
    let date: Date

    var body: some View {
        Text(ChatTime.dayLabel(date))
            .font(.caption2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.secondary.opacity(0.1), in: Capsule())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
    }
}

#Preview {
    VStack(spacing: 10) {
        ChatDayChip(date: .now)
        MessageBubble(
            message: ChatMessage(senderId: "1", senderName: "Layla Khalid", kind: .text,
                                 text: "Anyone free Saturday for pottery?", photoURL: nil, sentAt: .now),
            isMine: false, showSenderName: true)
        MessageBubble(
            message: ChatMessage(senderId: "2", senderName: "Me", kind: .text,
                                 text: "Yes! I booked the 4 pm slot.", photoURL: nil, sentAt: .now),
            isMine: true, showStatus: true)
    }
    .padding()
    .background(Color.phBackground)
}
