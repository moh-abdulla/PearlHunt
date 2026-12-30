import SwiftUI

/// What the long-press menu can do. Report and Block only appear on other people's messages.
struct MessageActions {
    var onReply: () -> Void
    var onCopy: () -> Void
    var onReport: (() -> Void)?
    var onBlock: (() -> Void)?
    /// Event chats: the host can pin a message as an announcement.
    var onPin: (() -> Void)? = nil
    /// My own messages: delete for everyone.
    var onDelete: (() -> Void)? = nil
    /// My own text messages: change the text.
    var onEdit: (() -> Void)? = nil
}

/// One message row: sender name (groups), the bubble or photo (with a quote if it's a reply),
/// "Sending… / Sent" under my last message, and the long-press menu.
struct MessageBubble: View {
    let message: ChatMessage
    let isMine: Bool
    var showSenderName: Bool = false
    var showStatus: Bool = false
    // Keep this order: ChatView passes these in the same order.
    var onPhotoTap: (() -> Void)? = nil
    var onActivityTap: (() -> Void)? = nil
    var onReplyTap: (() -> Void)? = nil
    var actions: MessageActions? = nil
    /// Tapping the sender's name (groups) opens their profile.
    var onSenderTap: (() -> Void)? = nil
    /// The message this one replies to has since been deleted — hide the quoted text.
    var replyIsDeleted = false

    var body: some View {
        VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
            if showSenderName {
                Button {
                    onSenderTap?()
                } label: {
                    Text(message.senderFirstName)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 4)
                        .frame(minHeight: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(onSenderTap == nil)
                .accessibilityLabel("\(message.senderName), view profile")
            }

            Group {
                if message.isDeleted {
                    deletedBubble
                } else {
                    switch message.kind {
                    case .photo: photo
                    case .activity: activityCard
                    case .text: textBubble
                    }
                }
            }
            .contextMenu {
                if let actions {
                    Button { actions.onReply() } label: {
                        Label("Reply", systemImage: "arrowshape.turn.up.left")
                    }
                    Button { actions.onCopy() } label: {
                        Label(message.kind == .photo ? "Copy link" : "Copy", systemImage: "doc.on.doc")
                    }
                    if let onEdit = actions.onEdit {
                        Button { onEdit() } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                    }
                    if let onPin = actions.onPin {
                        Button { onPin() } label: {
                            Label("Pin as announcement", systemImage: "pin")
                        }
                    }
                    if let onDelete = actions.onDelete {
                        Button(role: .destructive) { onDelete() } label: {
                            Label("Delete message", systemImage: "trash")
                        }
                    }
                    if let onReport = actions.onReport {
                        Button(role: .destructive) { onReport() } label: {
                            Label("Report message", systemImage: "flag")
                        }
                    }
                    if let onBlock = actions.onBlock {
                        Button(role: .destructive) { onBlock() } label: {
                            Label("Block sender", systemImage: "nosign")
                        }
                    }
                }
            }

            // "Edited" sits just under the bubble (like iMessage), so the bubble keeps its normal size.
            if message.isEdited || showStatus {
                HStack(spacing: 3) {
                    if message.isEdited {
                        Text("Edited")
                        if showStatus { Text("·") }
                    }
                    if showStatus {
                        Image(systemName: message.isPending ? "clock" : "checkmark")
                        Text(message.isPending ? "Sending…" : "Sent")
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(isMine ? .trailing : .leading, 4)
            }
        }
        .frame(maxWidth: 290, alignment: isMine ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    /// "You deleted this message" / "This message was deleted".
    private var deletedBubble: some View {
        Label(isMine ? "You deleted this message" : "This message was deleted", systemImage: "nosign")
            .font(.subheadline.italic())
            .foregroundStyle(.secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.3), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            )
    }

    /// My text bubbles are red, so the quote inside them uses white.
    private var quoteOnRedBubble: Bool { isMine && message.kind == .text }

    /// The quoted message at the top of a reply. Tap it to jump to the original.
    @ViewBuilder
    private var replyQuote: some View {
        if let reply = message.replyTo {
            Button {
                onReplyTap?()
            } label: {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(quoteOnRedBubble ? Color.white.opacity(0.8) : Color.phBrand)
                        .frame(width: 3)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(reply.senderName.split(separator: " ").first.map(String.init) ?? reply.senderName)
                            .font(.caption2.weight(.semibold))
                        Text(replyIsDeleted ? "Message deleted" : reply.text)
                            .font(.caption2)
                            .italic(replyIsDeleted)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }
                    .opacity(0.85)
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(6)
                .background(quoteOnRedBubble ? Color.white.opacity(0.15) : Color.secondary.opacity(0.1),
                            in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reply to \(reply.senderName): \(reply.text)")
        }
    }

    private var textBubble: some View {
        VStack(alignment: .leading, spacing: 6) {
            replyQuote
            Text(message.text)
        }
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
            if message.replyTo != nil {
                replyQuote
                    .foregroundStyle(Color.primary)
                    .frame(maxWidth: 220, alignment: isMine ? .trailing : .leading)
            }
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

    /// Prototype: shared activity card (photo, title, place · price · rating, "View activity").
    @ViewBuilder
    private var activityCard: some View {
        if let activity = message.activity {
            VStack(alignment: isMine ? .trailing : .leading, spacing: 3) {
                if message.replyTo != nil {
                    replyQuote
                        .foregroundStyle(Color.primary)
                        .frame(maxWidth: 230, alignment: isMine ? .trailing : .leading)
                }
                ChatActivityCard(activity: activity, width: 230) {
                    onActivityTap?()
                }
            }
        }
    }

    private var accessibilityText: String {
        let who = isMine ? "You" : message.senderName
        let what: String
        if message.isDeleted { return "\(who): message deleted" }
        switch message.kind {
        case .text: what = message.isEdited ? "\(message.text), edited" : message.text
        case .photo: what = "sent a photo"
        case .activity: what = "shared the activity \(message.activity?.title ?? "")"
        }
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
