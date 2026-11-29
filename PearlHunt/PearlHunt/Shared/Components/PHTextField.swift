import SwiftUI

/// The standard PearlHunt input field with a label, optional icon, error message
/// and a show/hide button for passwords.
///
///     PHTextField("Email", text: $email, systemImage: "envelope",
///                 prompt: "you@email.com", keyboard: .emailAddress,
///                 contentType: .emailAddress, error: emailError)
struct PHTextField: View {
    let label: String
    @Binding var text: String
    var systemImage: String? = nil
    var prompt: String = ""
    var isSecure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType? = nil
    var error: String? = nil

    @State private var isRevealed = false
    @FocusState private var isFocused: Bool

    init(_ label: String,
         text: Binding<String>,
         systemImage: String? = nil,
         prompt: String = "",
         isSecure: Bool = false,
         keyboard: UIKeyboardType = .default,
         contentType: UITextContentType? = nil,
         error: String? = nil) {
        self.label = label
        self._text = text
        self.systemImage = systemImage
        self.prompt = prompt
        self.isSecure = isSecure
        self.keyboard = keyboard
        self.contentType = contentType
        self.error = error
    }

    private var noAutocorrect: Bool { isSecure || keyboard == .emailAddress }

    private var borderColor: Color {
        if error != nil { return .phBrand }
        return isFocused ? .phInk : .phLine
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.phCaption)
                .foregroundStyle(Color.phInk2)

            HStack(spacing: 10) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .foregroundStyle(isFocused ? Color.phInk : Color.phInk3)
                        .frame(width: 20)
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
                .focused($isFocused)

                if isSecure {
                    Button {
                        isRevealed.toggle()
                    } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .foregroundStyle(Color.phInk3)
                            .frame(width: 32, height: 32)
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
                    .strokeBorder(borderColor, lineWidth: (error != nil || isFocused) ? 2 : 1)
            )
            .contentShape(Rectangle())
            .onTapGesture { isFocused = true }

            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.phFootnote)
                    .foregroundStyle(Color.phBrand)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.easeOut(duration: 0.15), value: isFocused)
        .animation(.easeOut(duration: 0.2), value: error)
    }
}

#Preview {
    @Previewable @State var email = ""
    @Previewable @State var password = "secret12"
    VStack(spacing: 16) {
        PHTextField("Email", text: $email, systemImage: "envelope", prompt: "you@email.com", keyboard: .emailAddress)
        PHTextField("Password", text: $password, systemImage: "lock", isSecure: true, error: "Incorrect email or password.")
    }
    .padding()
    .phScreenBackground()
}
