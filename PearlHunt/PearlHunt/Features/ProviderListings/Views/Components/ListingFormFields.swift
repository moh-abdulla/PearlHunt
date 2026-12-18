import SwiftUI

/// Small form pieces shared by the New listing and Edit listing screens.

/// The four-segment progress bar at the top of the listing form.
struct StepProgressBar: View {
    let step: Int
    var total = 4

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...total, id: \.self) { index in
                Capsule()
                    .fill(index <= step ? Color.phBrand : Color.phLine)
                    .frame(height: 5)
            }
        }
        .animation(.snappy, value: step)
        .accessibilityElement()
        .accessibilityLabel("Step \(step) of \(total)")
    }
}

/// "STEP 1 OF 4" above a step title such as "Basics".
struct StepHeading: View {
    let step: Int
    let title: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Step \(step) of 4").phOverline()
            Text(title)
                .font(.phTitle2)
                .foregroundStyle(Color.phInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A multi-line text box with a label, character counter and error message.
struct PHTextArea: View {
    let label: String
    @Binding var text: String
    var prompt = ""
    var limit: Int? = nil
    var error: String? = nil

    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)

            TextField(prompt, text: $text, axis: .vertical)
                .font(.phBody)
                .foregroundStyle(Color.phInk)
                .lineLimit(4, reservesSpace: true)
                .focused($isFocused)
                .padding(14)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                        .strokeBorder(error != nil ? Color.phBrand : (isFocused ? Color.phInk : Color.phLine),
                                      lineWidth: (error != nil || isFocused) ? 2 : 1)
                )

            HStack {
                if let error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .font(.phFootnote)
                        .foregroundStyle(Color.phBrand)
                }
                Spacer()
                if let limit, !text.isEmpty {
                    Text("\(text.count) / \(limit)")
                        .font(.phFootnote)
                        .foregroundStyle(text.count > limit ? Color.phBrand : Color.phInk2)
                }
            }
        }
    }
}

/// A field-styled dropdown, e.g. the Category picker.
struct PHDropdown<Value: Hashable & Identifiable>: View {
    let label: String
    @Binding var selection: Value?
    let options: [Value]
    let title: (Value) -> String
    var prompt = "Choose…"

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)

            Menu {
                ForEach(options) { option in
                    Button(title(option)) { selection = option }
                }
            } label: {
                HStack {
                    Text(selection.map(title) ?? prompt)
                        .font(.phBody)
                        .foregroundStyle(selection == nil ? Color.phInk3 : Color.phInk)
                    Spacer()
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.phInk2)
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 52)
                .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous).strokeBorder(Color.phLine))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }
}

/// The bar pinned to the bottom of form screens, holding Back / Next style buttons.
struct BottomActionBar<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(spacing: PHSpacing.s) {
            content()
        }
        .padding(.horizontal, PHSpacing.l)
        .padding(.top, PHSpacing.s)
        .padding(.bottom, PHSpacing.xs)
        .background(Color.phBackground)
        .overlay(alignment: .top) { Divider().overlay(Color.phLine) }
    }
}
