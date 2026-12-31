import SwiftUI
import LinkPresentation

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
    /// ❤️ 👍 😂 😮 😢 🙏 — tapping your current reaction again removes it.
    var onReact: ((String) -> Void)? = nil
    /// The emoji I've already reacted with (shown as selected).
    var myReaction: String? = nil
    var onForward: (() -> Void)? = nil
    var onStar: (() -> Void)? = nil
    var isStarred = false
    /// Any chat: pin / unpin this message at the top.
    var onPinMessage: (() -> Void)? = nil
    var isPinned = false
    /// My own messages: who has read it.
    var onInfo: (() -> Void)? = nil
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
    /// "Seen" / "Seen by 3" instead of "Sent" (read receipts).
    var seenLabel: String? = nil
    /// Tapping the reactions under the bubble shows who reacted.
    var onReactionsTap: (() -> Void)? = nil
    /// Swipe right on a message to reply.
    var onSwipeReply: (() -> Void)? = nil
    /// Polls: tap an option to vote, and "View votes".
    var onVote: ((Int) -> Void)? = nil
    var onSeeVotes: (() -> Void)? = nil
    /// The signed-in user (for "your vote" and highlighting messages that mention you).
    var myId: String = ""

    @State private var swipeOffset: CGFloat = 0
    private let swipeTrigger: CGFloat = 60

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

            if message.isForwarded && !message.isDeleted {
                Label("Forwarded", systemImage: "arrowshape.turn.up.right")
                    .font(.caption2.italic())
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }

            Group {
                if message.isDeleted {
                    deletedBubble
                } else {
                    switch message.kind {
                    case .photo: photo
                    case .activity: activityCard
                    case .text: textBubble
                    case .poll: pollCard
                    }
                }
            }
            .contextMenu {
                if let actions {
                    if let onReact = actions.onReact {
                        // Quick reactions as a row at the top of the menu.
                        ControlGroup {
                            ForEach(ChatMessage.quickReactions.prefix(3), id: \.self) { emoji in
                                Button { onReact(emoji) } label: {
                                    Text(actions.myReaction == emoji ? "\(emoji)✓" : emoji)
                                }
                            }
                            Menu {
                                ForEach(ChatMessage.quickReactions.dropFirst(3), id: \.self) { emoji in
                                    Button(actions.myReaction == emoji ? "\(emoji)  ✓" : emoji) { onReact(emoji) }
                                }
                            } label: {
                                Label("More", systemImage: "face.smiling")
                            }
                        }
                    }
                    Button { actions.onReply() } label: {
                        Label("Reply", systemImage: "arrowshape.turn.up.left")
                    }
                    if let onForward = actions.onForward {
                        Button { onForward() } label: {
                            Label("Forward", systemImage: "arrowshape.turn.up.right")
                        }
                    }
                    Button { actions.onCopy() } label: {
                        Label(message.kind == .photo ? "Copy link" : "Copy", systemImage: "doc.on.doc")
                    }
                    if let onEdit = actions.onEdit {
                        Button { onEdit() } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                    }
                    if let onStar = actions.onStar {
                        Button { onStar() } label: {
                            Label(actions.isStarred ? "Unstar" : "Star", systemImage: actions.isStarred ? "star.slash" : "star")
                        }
                    }
                    if let onPinMessage = actions.onPinMessage {
                        Button { onPinMessage() } label: {
                            Label(actions.isPinned ? "Unpin" : "Pin", systemImage: actions.isPinned ? "pin.slash" : "pin")
                        }
                    }
                    if let onInfo = actions.onInfo {
                        Button { onInfo() } label: {
                            Label("Info", systemImage: "info.circle")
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

            // Reactions under the bubble: "❤️ 2  😂". Tap to see who reacted.
            if !message.isDeleted, !message.reactionCounts.isEmpty {
                reactionsRow
            }

            // "Edited" / ⭐ / "Seen" sit just under the bubble (like iMessage), so the bubble keeps its size.
            if message.isEdited || showStatus || isStarredHere {
                HStack(spacing: 3) {
                    if isStarredHere {
                        Image(systemName: "star.fill")
                            .foregroundStyle(Color.orange)
                            .accessibilityLabel("Starred")
                    }
                    if message.isEdited {
                        Text("Edited")
                    }
                    if showStatus {
                        if message.isEdited || isStarredHere { Text("·") }
                        if message.isPending {
                            Image(systemName: "clock")
                            Text("Sending…")
                        } else if let seenLabel {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(Color.phBrand)
                            Text(seenLabel)
                        } else {
                            Image(systemName: "checkmark")
                            Text("Sent")
                        }
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                .padding(isMine ? .trailing : .leading, 4)
            }
        }
        // Swipe right to reply: the row follows your finger and a reply arrow appears.
        .offset(x: swipeOffset)
        .background(alignment: .leading) {
            if swipeOffset > 8 {
                Image(systemName: "arrowshape.turn.up.left.circle.fill")
                    .font(.title3)
                    .foregroundStyle(swipeOffset >= swipeTrigger ? Color.phBrand : Color.secondary)
                    .opacity(Double(min(swipeOffset / swipeTrigger, 1)))
                    .padding(.leading, 4)
            }
        }
        .simultaneousGesture(swipeToReply)
        .frame(maxWidth: 290, alignment: isMine ? .trailing : .leading)
        .frame(maxWidth: .infinity, alignment: isMine ? .trailing : .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityText)
    }

    private var isStarredHere: Bool { actions?.isStarred ?? false }

    private var swipeToReply: some Gesture {
        DragGesture(minimumDistance: 20)
            .onChanged { value in
                // Only rightward, mostly sideways drags — up/down still scrolls.
                guard onSwipeReply != nil, !message.isDeleted,
                      value.translation.width > 0,
                      abs(value.translation.width) > abs(value.translation.height) * 1.5 else { return }
                let newOffset = min(value.translation.width * 0.6, swipeTrigger + 20)
                if swipeOffset < swipeTrigger && newOffset >= swipeTrigger {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                }
                swipeOffset = newOffset
            }
            .onEnded { _ in
                if swipeOffset >= swipeTrigger { onSwipeReply?() }
                withAnimation(.spring(duration: 0.25)) { swipeOffset = 0 }
            }
    }

    private var reactionsRow: some View {
        Button {
            onReactionsTap?()
        } label: {
            HStack(spacing: 4) {
                ForEach(message.reactionCounts, id: \.emoji) { item in
                    HStack(spacing: 2) {
                        Text(item.emoji)
                        if item.count > 1 {
                            Text("\(item.count)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .font(.footnote)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Color(UIColor.secondarySystemGroupedBackground), in: Capsule())
            .overlay(Capsule().stroke(Color.secondary.opacity(0.25), lineWidth: 1))
            // Tucks slightly under a text bubble; photos have a caption under them, so no tuck there.
            .padding(.top, message.photoURL == nil ? -8 : 2)
            .padding(.horizontal, 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reactions: " + message.reactionCounts.map { "\($0.emoji) \($0.count)" }.joined(separator: ", "))
        .accessibilityHint("Shows who reacted")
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

    /// This message @mentions me (shown with a coloured edge).
    private var mentionsMe: Bool { !isMine && !myId.isEmpty && message.isMentioning(myId) }

    private var textBubble: some View {
        VStack(alignment: .leading, spacing: 6) {
            replyQuote
            Text(ChatTextFormatter.attributed(message.text, onRed: isMine))
            if let url = ChatTextFormatter.firstURL(in: message.text) {
                LinkPreviewCard(url: url, onRed: isMine)
            }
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
                        .stroke(mentionsMe ? Color.phBrand : Color.secondary.opacity(0.2),
                                lineWidth: mentionsMe ? 1.5 : 1)
                }
            }
            .opacity(message.isPending ? 0.7 : 1)
            // Double-tap a message to ❤️ it (like Instagram / iMessage).
            .onTapGesture(count: 2) {
                guard let onReact = actions?.onReact else { return }
                onReact("❤️")
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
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

    /// Poll: question, options with live results. Tap an option to vote (tap again to remove).
    @ViewBuilder
    private var pollCard: some View {
        if let poll = message.poll {
            let total = max(message.voterCount, 1)
            let mine = message.myVotes(myId)
            VStack(alignment: .leading, spacing: 10) {
                Label("Poll", systemImage: "chart.bar.fill")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.phBrand)
                Text(poll.question)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.primary)
                Text(poll.allowsMultiple ? "Choose one or more" : "Choose one")
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                ForEach(Array(poll.options.enumerated()), id: \.offset) { index, option in
                    let count = message.voteCount(for: index)
                    let chosen = mine.contains(index)
                    Button {
                        onVote?(index)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: chosen
                                      ? (poll.allowsMultiple ? "checkmark.square.fill" : "checkmark.circle.fill")
                                      : (poll.allowsMultiple ? "square" : "circle"))
                                    .foregroundStyle(chosen ? Color.phBrand : Color.secondary)
                                Text(option)
                                    .font(.subheadline)
                                    .foregroundStyle(Color.primary)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                                Text("\(count)")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.secondary.opacity(0.15))
                                    Capsule().fill(Color.phBrand)
                                        .frame(width: geometry.size.width * CGFloat(count) / CGFloat(total))
                                }
                            }
                            .frame(height: 5)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(onVote == nil || message.isPending)
                    .accessibilityLabel("\(option), \(count) vote\(count == 1 ? "" : "s")")
                    .accessibilityAddTraits(chosen ? .isSelected : [])
                }

                Divider()
                Button {
                    onSeeVotes?()
                } label: {
                    Text(message.voterCount == 0 ? "No votes yet"
                         : "View votes · \(message.voterCount) voted")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.phBrand)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 32)
                }
                .buttonStyle(.plain)
                .disabled(message.voterCount == 0)
            }
            .padding(12)
            .frame(width: 260)
            .background(Color(UIColor.secondarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.secondary.opacity(0.2), lineWidth: 1))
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
        case .poll: what = "poll: \(message.poll?.question ?? "")"
        }
        var label = "\(who): \(what), \(ChatTime.timeLabel(message.sentAt))"
        if message.isForwarded { label = "Forwarded. " + label }
        if isStarredHere { label += ", starred" }
        if let seenLabel, showStatus { label += ", \(seenLabel)" }
        return label
    }
}

/// Turns message text into styled text: links are tappable, @mentions are bold.
enum ChatTextFormatter {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
    private static let mentionPattern = try? NSRegularExpression(pattern: "@[\\p{L}0-9_]+")

    static func attributed(_ text: String, onRed: Bool) -> AttributedString {
        var result = AttributedString(text)
        let ns = text as NSString
        let full = NSRange(location: 0, length: ns.length)

        mentionPattern?.enumerateMatches(in: text, range: full) { match, _, _ in
            guard let range = match.flatMap({ Range($0.range, in: text) }),
                  let attributed = Range(range, in: result) else { return }
            result[attributed].font = .subheadline.weight(.bold)
            if !onRed { result[attributed].foregroundColor = Color.phBrand }
        }
        detector?.enumerateMatches(in: text, range: full) { match, _, _ in
            guard let match, let url = match.url,
                  let range = Range(match.range, in: text),
                  let attributed = Range(range, in: result) else { return }
            result[attributed].link = url
            result[attributed].underlineStyle = .single
            result[attributed].foregroundColor = onRed ? .white : Color.phBrand
        }
        return result
    }

    static func firstURL(in text: String) -> URL? {
        let ns = text as NSString
        let match = detector?.firstMatch(in: text, range: NSRange(location: 0, length: ns.length))
        guard let url = match?.url, url.scheme?.hasPrefix("http") == true else { return nil }
        return url
    }
}

/// A link preview under a message: the website's picture, title and address.
struct LinkPreviewCard: View {
    let url: URL
    var onRed = false
    @State private var title: String?
    @State private var image: UIImage?

    var body: some View {
        Link(destination: url) {
            VStack(alignment: .leading, spacing: 0) {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 110)
                        .frame(maxWidth: .infinity)
                        .clipped()
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title ?? url.host() ?? url.absoluteString)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(url.host() ?? "")
                        .font(.caption2)
                        .opacity(0.75)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .foregroundStyle(onRed ? Color.white : Color.primary)
            .background(onRed ? Color.white.opacity(0.15) : Color.secondary.opacity(0.1),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .frame(maxWidth: 240)
        }
        .task(id: url) { await load() }
        .accessibilityLabel("Link: \(title ?? url.absoluteString)")
    }

    private func load() async {
        if let cached = LinkPreviewCache.shared.entries[url] {
            title = cached.title
            image = cached.image
            return
        }
        let provider = LPMetadataProvider()
        provider.timeout = 8
        guard let metadata = try? await provider.startFetchingMetadata(for: url) else { return }
        title = metadata.title
        if let imageProvider = metadata.imageProvider {
            image = await withCheckedContinuation { continuation in
                imageProvider.loadObject(ofClass: UIImage.self) { object, _ in
                    continuation.resume(returning: object as? UIImage)
                }
            }
        }
        LinkPreviewCache.shared.entries[url] = (title, image)
    }
}

/// Remembers link previews so scrolling doesn't fetch them again.
@MainActor
final class LinkPreviewCache {
    static let shared = LinkPreviewCache()
    var entries: [URL: (title: String?, image: UIImage?)] = [:]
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
