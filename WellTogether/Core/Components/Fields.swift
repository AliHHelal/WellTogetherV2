import SwiftUI

/// Labelled single-line text field with optional inline error.
struct WTTextField: View {
    let title: String
    @Binding var text: String
    var prompt: String = ""
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .sentences
    var error: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).wtSectionLabel()
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(WTColor.textMuted))
                .keyboardType(keyboard)
                .textInputAutocapitalization(capitalization)
                .foregroundStyle(WTColor.textPrimary)
                .padding(14)
                .background(WTColor.surface1.opacity(0.7), in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
                        .strokeBorder(error == nil ? WTColor.border : WTColor.error, lineWidth: 1)
                )
            if let error {
                Text(error).font(.footnote).foregroundStyle(WTColor.error)
            }
        }
    }
}

/// Password field with show / hide toggle (used by Login / Sign Up).
struct WTSecureField: View {
    let title: String
    @Binding var text: String
    var prompt: String = ""
    var error: String? = nil
    @State private var isRevealed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).wtSectionLabel()
            HStack {
                Group {
                    if isRevealed {
                        TextField("", text: $text, prompt: Text(prompt).foregroundStyle(WTColor.textMuted))
                    } else {
                        SecureField("", text: $text, prompt: Text(prompt).foregroundStyle(WTColor.textMuted))
                    }
                }
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(WTColor.textPrimary)

                Button {
                    isRevealed.toggle()
                } label: {
                    Image(systemName: isRevealed ? "eye.slash" : "eye")
                        .foregroundStyle(WTColor.textSecondary)
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(WTColor.surface1.opacity(0.7), in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
                    .strokeBorder(error == nil ? WTColor.border : WTColor.error, lineWidth: 1)
            )
            if let error {
                Text(error).font(.footnote).foregroundStyle(WTColor.error)
            }
        }
    }
}

/// Multi-line text field (bio, notes, feedback…).
struct WTTextArea: View {
    let title: String
    @Binding var text: String
    var prompt: String = ""
    var lines: ClosedRange<Int> = 3...6
    var footnote: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).wtSectionLabel()
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(WTColor.textMuted), axis: .vertical)
                .lineLimit(lines)
                .foregroundStyle(WTColor.textPrimary)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WTColor.surface1.opacity(0.7), in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
                        .strokeBorder(WTColor.border, lineWidth: 1)
                )
            if let footnote {
                Text(footnote).font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
        }
    }
}

/// Search box with magnifier + clear button.
struct WTSearchField: View {
    @Binding var text: String
    var prompt: String = "Search"

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(WTColor.textSecondary)
            TextField("", text: $text, prompt: Text(prompt).foregroundStyle(WTColor.textMuted))
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(WTColor.textPrimary)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(WTColor.textMuted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 46)
        .wtGlass(radius: WTRadius.control)
    }
}

/// Label + control row used inside forms (Menu pickers, steppers, date pickers).
struct FormRow<Control: View>: View {
    let title: String
    @ViewBuilder var control: () -> Control

    var body: some View {
        HStack {
            Text(title).font(.body).foregroundStyle(WTColor.textPrimary)
            Spacer(minLength: 12)
            control()
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .wtGlass(radius: WTRadius.control)
    }
}
