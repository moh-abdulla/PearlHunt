import SwiftUI

/// The PearlHunt badge: a scalloped pearl-red seal with a white ring and a pearl highlight.
struct PearlMark: View {
    var size: CGFloat = 64

    var body: some View {
        ZStack {
            ScallopShape(bumps: 16, depth: 0.10)
                .fill(Color(hex: 0xC8102E))
            Circle()
                .strokeBorder(.white, lineWidth: size * 0.055)
                .padding(size * 0.2)
            Circle()
                .fill(Color(hex: 0xF4B6C0))
                .frame(width: size * 0.12, height: size * 0.12)
                .offset(x: -size * 0.1, y: -size * 0.1)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// "PearlHunt" with "Hunt" in pearl red.
struct PearlWordmark: View {
    var size: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            Text("Pearl").foregroundStyle(Color.phInk)
            Text("Hunt").foregroundStyle(Color.phBrand)
        }
        .font(.system(size: size, weight: .bold, design: .rounded))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("PearlHunt")
    }
}

/// A circle with a wavy, seal-like edge.
struct ScallopShape: Shape {
    var bumps: Int = 16
    var depth: Double = 0.1

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = Double(min(rect.width, rect.height)) / 2
        var path = Path()
        let steps = 360
        for step in 0...steps {
            let angle = Double(step) / Double(steps) * 2 * .pi
            let r = radius * (1 - depth / 2 + depth / 2 * cos(Double(bumps) * angle))
            let point = CGPoint(x: center.x + CGFloat(r * cos(angle)), y: center.y + CGFloat(r * sin(angle)))
            if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        path.closeSubpath()
        return path
    }
}

#Preview {
    VStack(spacing: 16) {
        PearlMark(size: 120)
        PearlWordmark(size: 40)
    }
    .padding()
    .phScreenBackground()
}
