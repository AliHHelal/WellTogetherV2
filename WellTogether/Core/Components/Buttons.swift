import SwiftUI

/// THE primary action on a screen — hot orange fill, charcoal text.
/// Rule: at most ONE per screen.
struct PrimaryButton: View {
    let title: String
    var systemImage: String? = nil
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title).fontWeight(.semibold)
            }
            .font(.body)
            .foregroundStyle(WTColor.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                WTColor.orange.opacity(isEnabled ? 1 : 0.35),
                in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// Glass button for secondary actions (Cancel, Create Goal, …).
struct SecondaryButton: View {
    let title: String
    var systemImage: String? = nil
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title).fontWeight(.semibold)
            }
            .font(.body)
            .foregroundStyle(WTColor.textPrimary.opacity(isEnabled ? 1 : 0.4))
            .frame(maxWidth: .infinity, minHeight: 52)
            .wtGlass(radius: WTRadius.control)
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

/// Destructive secondary action (Log Out, Decline, …) — error-coloured text on glass.
struct DestructiveButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title).fontWeight(.semibold)
            }
            .font(.body)
            .foregroundStyle(WTColor.error)
            .frame(maxWidth: .infinity, minHeight: 52)
            .wtGlass(radius: WTRadius.control)
        }
        .buttonStyle(.plain)
    }
}

/// Plain text link ("Forgot Password?", "Back to Friends").
struct LinkButton: View {
    let title: String
    var systemImage: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(WTColor.orangeText)
            .frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

/// Small button used inside list rows (Accept / Decline / Add as Friend …).
struct CompactButton: View {
    enum Style { case filled, outlined, destructive }

    let title: String
    var style: Style = .outlined
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(foreground)
                .padding(.horizontal, 14)
                .frame(minHeight: 34)
                .background {
                    switch style {
                    case .filled:
                        Capsule().fill(WTColor.orange)
                    case .outlined:
                        Capsule().strokeBorder(WTColor.border, lineWidth: 1)
                    case .destructive:
                        Capsule().strokeBorder(WTColor.error.opacity(0.6), lineWidth: 1)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    /// The text colour for each button style.
    private var foreground: Color {
        switch style {
        case .filled: return WTColor.onAccent
        case .outlined: return WTColor.textPrimary
        case .destructive: return WTColor.error
        }
    }
}
