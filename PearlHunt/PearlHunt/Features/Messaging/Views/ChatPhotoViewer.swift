import SwiftUI

/// Prototype: PhotoViewer_Hadi_202402220
/// Full-screen photo on black, with sender + time, share, and pinch to zoom.
struct ChatPhotoViewer: View {
    let message: ChatMessage
    @Environment(\.dismiss) private var dismiss
    @State private var zoom: CGFloat = 1

    private var fullURL: URL? { message.photoURL.flatMap(URL.init(string:)) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let fullURL {
                AsyncImage(url: fullURL) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFit()
                            .scaleEffect(zoom)
                            .gesture(
                                MagnifyGesture()
                                    .onChanged { zoom = max(1, min($0.magnification, 4)) }
                                    .onEnded { _ in withAnimation(.spring) { zoom = 1 } }
                            )
                    } else if phase.error != nil {
                        Label("Couldn't load photo", systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.white)
                    } else {
                        ProgressView().tint(.white)
                    }
                }
            }
        }
        .overlay(alignment: .top) {
            HStack(spacing: 14) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 18, weight: .semibold))
                }
                .accessibilityLabel("Close")

                VStack(alignment: .leading, spacing: 1) {
                    Text(message.senderName)
                        .font(.subheadline.weight(.semibold))
                    Text("\(ChatTime.dayLabel(message.sentAt)) \(ChatTime.timeLabel(message.sentAt))")
                        .font(.caption)
                        .opacity(0.7)
                }

                Spacer()

                if let fullURL {
                    ShareLink(item: fullURL) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 18, weight: .semibold))
                    }
                    .accessibilityLabel("Share photo")
                }
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .padding(.top, 8)
        }
        .statusBarHidden(false)
    }
}
