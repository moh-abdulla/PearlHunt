import SwiftUI

/// A centered confirmation card over a dimmed screen, like "Archive this listing?" in the Figma.
/// Shown as a transparent full-screen cover so it also dims the navigation and tab bars.
///
///     .phDialog(isPresented: $showArchive) {
///         PHDialogCard(systemImage: "eye", title: "Archive this listing?", message: "…") { … }
///     }
extension View {
    func phDialog<Content: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) -> some View {
        fullScreenCover(isPresented: isPresented) {
            PHDialogContainer(content: content)
                .presentationBackground(.clear)
        }
        .transaction(value: isPresented.wrappedValue) { $0.disablesAnimations = true }
    }
}

/// Fades the dimmed background and pops the card in once the cover is on screen.
private struct PHDialogContainer<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var isVisible = false

    var body: some View {
        ZStack {
            Color.black.opacity(isVisible ? 0.4 : 0)
                .ignoresSafeArea()
            if isVisible {
                content()
                    .padding(.horizontal, PHSpacing.l)
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
            }
        }
        .onAppear {
            withAnimation(.spring(duration: 0.3)) { isVisible = true }
        }
    }
}

/// The white dialog card: optional icon, title, message, extra content and buttons.
struct PHDialogCard<Extra: View, Buttons: View>: View {
    var systemImage: String? = nil
    var iconTint: Color = .phInk2
    var iconBackground: Color = .phSand
    let title: String
    let message: String
    var alignment: HorizontalAlignment = .center
    @ViewBuilder var extra: () -> Extra
    @ViewBuilder var buttons: () -> Buttons

    var body: some View {
        VStack(alignment: alignment, spacing: PHSpacing.s) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(iconTint)
                    .frame(width: 52, height: 52)
                    .background(iconBackground, in: Circle())
            }
            Text(title)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
            Text(message)
                .font(.phSubhead)
                .foregroundStyle(Color.phInk2)
                .multilineTextAlignment(alignment == .center ? .center : .leading)
            extra()
            buttons()
                .padding(.top, PHSpacing.xxs)
        }
        .padding(PHSpacing.l)
        .frame(maxWidth: 360)
        .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.xl, style: .continuous))
        .shadow(color: .black.opacity(0.15), radius: 24, y: 8)
    }
}

extension PHDialogCard where Extra == EmptyView {
    init(systemImage: String? = nil, iconTint: Color = .phInk2, iconBackground: Color = .phSand,
         title: String, message: String, alignment: HorizontalAlignment = .center,
         @ViewBuilder buttons: @escaping () -> Buttons) {
        self.init(systemImage: systemImage, iconTint: iconTint, iconBackground: iconBackground,
                  title: title, message: message, alignment: alignment,
                  extra: { EmptyView() }, buttons: buttons)
    }
}

/// Closes a `phDialog` without the default slide-down animation.
@MainActor
func dismissDialog(_ isPresented: Binding<Bool>) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction) { isPresented.wrappedValue = false }
}
