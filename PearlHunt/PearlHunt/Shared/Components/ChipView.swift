import SwiftUI

/// A selectable pill used for category filters and choices.
///
///     ChipView("Pottery", isSelected: selected == "Pottery") { selected = "Pottery" }
struct ChipView: View {
    let title: String
    var systemImage: String? = nil
    let isSelected: Bool
    let action: () -> Void

    init(_ title: String, systemImage: String? = nil, isSelected: Bool, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage { Image(systemName: systemImage).imageScale(.small) }
                Text(title)
            }
            .font(.phCallout)
            .foregroundStyle(isSelected ? Color.phBackground : Color.phInk)
            .padding(.horizontal, 16)
            .frame(minHeight: 40)
            .background(isSelected ? Color.phInk : Color.phSurface, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? Color.clear : Color.phLine, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .animation(.snappy(duration: 0.2), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var selected = "All"
    ScrollView(.horizontal, showsIndicators: false) {
        HStack {
            ForEach(["All", "Pottery", "Water sports", "Cooking", "Arts & crafts"], id: \.self) { name in
                ChipView(name, isSelected: selected == name) { selected = name }
            }
        }
        .padding()
    }
    .phScreenBackground()
}
