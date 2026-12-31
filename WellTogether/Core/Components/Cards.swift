import SwiftUI

/// Glass container with standard padding.
struct WTCard<Content: View>: View {
    var padding: CGFloat = 16
    var tint: Color? = nil
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .wtGlass(tint: tint)
    }
}

/// Rounded square with an SF Symbol — the icon style used all over the hi-fi design.
struct IconTile: View {
    let systemName: String
    var tint: Color = WTColor.orange
    var size: CGFloat = 40

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: size * 0.45, weight: .semibold))
            .foregroundStyle(tint)
            .frame(width: size, height: size)
            .background(tint.opacity(0.18), in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

/// Tappable list row: icon tile · title / subtitle · chevron.
struct NavRow: View {
    let systemImage: String
    var tint: Color = WTColor.orange
    let title: String
    var subtitle: String? = nil
    var badge: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                IconTile(systemName: systemImage, tint: tint)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(WTColor.textPrimary)
                    if let subtitle {
                        Text(subtitle).wtSecondaryText()
                    }
                }
                Spacer(minLength: 8)
                if let badge {
                    Text(badge)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(WTColor.onAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(WTColor.orange, in: Capsule())
                }
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WTColor.textMuted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .wtGlass()
        }
        .buttonStyle(.plain)
    }
}

/// Small grey caps label above a group.
struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text).wtSectionLabel()
    }
}

/// Big number + unit + caption (used in "Today at a glance").
struct StatBlock: View {
    let label: String
    let value: String
    var unit: String? = nil
    var tint: Color = WTColor.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).wtSectionLabel()
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 30, weight: .black))
                    .fontWidth(.condensed)
                    .foregroundStyle(tint)
                if let unit {
                    Text(unit).font(.subheadline).foregroundStyle(WTColor.textSecondary)
                }
            }
        }
    }
}

/// Circle avatar: an uploaded photo if there is one, otherwise an SF Symbol or initials.
struct AvatarView: View {
    let name: String
    var symbol: String? = nil
    var imageURL: URL? = nil
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle().fill(WTColor.surface2)
            if let imageURL {
                AsyncImage(url: imageURL) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder   // while loading, or if it fails to load
                    }
                }
                .frame(width: size, height: size)
                .clipShape(Circle())
            } else {
                placeholder
            }
            Circle().strokeBorder(WTColor.border, lineWidth: 1)
        }
        .frame(width: size, height: size)
    }

    /// Shown when there is no photo: the chosen symbol, or the person's initials.
    @ViewBuilder
    private var placeholder: some View {
        if let symbol {
            Image(systemName: symbol)
                .font(.system(size: size * 0.42, weight: .semibold))
                .foregroundStyle(WTColor.orangeText)
        } else {
            Text(initials)
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(WTColor.textPrimary)
        }
    }

    /// "AM" — used by screens that show the same initials outside the avatar circle.
    var initialsText: String { initials }

    /// The first letters of the first two names, for example "LK".
    private var initials: String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map { String($0) }.joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }
}

/// Info / success / warning / error banner.
struct InlineMessage: View {
    enum Kind { case info, success, warning, error }

    let text: String
    var kind: Kind = .info

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbol)
                .foregroundStyle(color)
            Text(text)
                .font(.footnote)
                .foregroundStyle(WTColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous).strokeBorder(color.opacity(0.35), lineWidth: 1))
    }

    /// The colour for each kind of message.
    private var color: Color {
        switch kind {
        case .info: return WTColor.blue
        case .success: return WTColor.success
        case .warning: return WTColor.warning
        case .error: return WTColor.error
        }
    }

    /// The icon for each kind of message, so the meaning does not depend on colour alone.
    private var symbol: String {
        switch kind {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }
}

/// Shown in place of an empty list, with a short explanation.
struct EmptyStateView: View {
    let systemImage: String
    let title: String
    var message: String? = nil

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(WTColor.textMuted)
            Text(title).font(.headline).foregroundStyle(WTColor.textPrimary)
            if let message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(WTColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
