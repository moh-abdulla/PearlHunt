import SwiftUI

/// Shown for a moment at launch while Firebase checks if someone is signed in.
struct SplashView: View {
    @State private var pulse = false

    var body: some View {
        VStack(spacing: 20) {
            PearlMark(size: 96)
                .scaleEffect(pulse ? 1.04 : 0.96)
                .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: pulse)
            PearlWordmark(size: 32)
            ProgressView()
                .tint(.phInk3)
                .padding(.top, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.phBackground.ignoresSafeArea())
        .onAppear { pulse = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PearlHunt is loading")
    }
}

#Preview { SplashView() }
