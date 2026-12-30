import SwiftUI

/// F5: a text field that looks exactly like the team's `PHTextField`, but lets the screen
/// move focus between fields (so the keyboard's "Next" key jumps to the next field, as the
/// iOS Human Interface Guidelines expect). Used on the log in screen.
struct AuthFormField<Field: Hashable>: View {
    let label: String
    @Binding var text: String
    var systemImage: String? = nil
    var prompt: String = ""
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var submitLabel: SubmitLabel = .return
    var error: String? = nil
    let focus: FocusState<Field?>.Binding
    let field: Field
    var onSubmit: () -> Void = {}

    @State private var isRevealed = false

    private var isFocused: Bool { focus.wrappedValue == field }
    private var noAutocorrect: Bool { isSecure || keyboard == .emailAddress || contentType == .username }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)
                .accessibilityHidden(true)   // read as the field's own label below

            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(isFocused ? Color.phInk : Color.phInk3)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                }

                Group {
                    if isSecure && !isRevealed {
                        SecureField(prompt, text: $text)
                    } else {
                        TextField(prompt, text: $text)
                    }
                }
                .font(.phBody)
                .foregroundStyle(Color.phInk)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(noAutocorrect ? .never : .sentences)
                .autocorrectionDisabled(noAutocorrect)
                .submitLabel(submitLabel)
                .onSubmit(onSubmit)
                .focused(focus, equals: field)
                .accessibilityLabel(label)
                .accessibilityHint(error ?? "")

                if isSecure {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .foregroundStyle(Color.phInk3)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 52)
            .background(Color.phSurface, in: RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: PHRadius.m, style: .continuous)
                    .strokeBorder(error != nil ? Color.phBrand : (isFocused ? Color.phInk : Color.phLine),
                                  lineWidth: (error != nil || isFocused) ? 2 : 1)
            )
            .contentShape(Rectangle())
            .onTapGesture { focus.wrappedValue = field }

            if let error, !error.isEmpty {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phBrand)
            }
        }
        .animation(.easeOut(duration: 0.15), value: isFocused)
    }
}
