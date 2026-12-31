import SwiftUI

// MARK: - Progress

/// Horizontal progress bar. Lime by default (progress / streaks / achievements).
struct WTProgressBar: View {
    var value: Double              // 0...1
    var tint: Color = WTColor.lime
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(WTColor.surface2.opacity(0.9))
                Capsule()
                    .fill(tint)
                    .frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityValue(Text(Format.percent(value)))
    }
}

/// Circular progress with a centre label ("2/3").
struct RingProgress: View {
    var fraction: Double
    var label: String
    var tint: Color = WTColor.lime
    var size: CGFloat = 72
    var lineWidth: CGFloat = 9

    var body: some View {
        ZStack {
            Circle().stroke(WTColor.surface2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0, min(1, fraction)))
                .stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(label)
                .font(.system(size: size * 0.26, weight: .black))
                .fontWidth(.condensed)
                .foregroundStyle(WTColor.textPrimary)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Filters / chips

/// Segmented glass filter ("All | Unlocked | Locked"). Selected segment gets an orange outline.
struct FilterChips<T: Hashable>: View {
    let options: [T]
    @Binding var selection: T
    let label: (T) -> String

    var body: some View {
        HStack(spacing: 4) {
            ForEach(options, id: \.self) { option in
                Button {
                    withAnimation(.snappy) { selection = option }
                } label: {
                    Text(label(option))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .foregroundStyle(selection == option ? WTColor.orangeText : WTColor.textSecondary)
                        .background {
                            if selection == option {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(WTColor.orange, lineWidth: 1.5)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .wtGlass(radius: 16)
    }
}

/// Pill for single- or multi-select groups (equipment, interests, moods…).
struct SelectableChip: View {
    let title: String
    var systemImage: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .foregroundStyle(isSelected ? WTColor.orangeText : WTColor.textPrimary)
            .background {
                Capsule().fill(isSelected ? WTColor.orange.opacity(0.16) : WTColor.surface1.opacity(0.6))
            }
            .overlay {
                Capsule().strokeBorder(isSelected ? WTColor.orange : WTColor.border, lineWidth: isSelected ? 1.5 : 1)
            }
        }
        .buttonStyle(.plain)
    }
}

/// Wrapping layout for chips.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    /// Works out the space needed when the items wrap onto new lines.
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var usedWidth: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            usedWidth = max(usedWidth, x - spacing)
        }
        return CGSize(width: usedWidth, height: y + rowHeight)
    }

    /// Places the items from left to right and starts a new line when one is full.
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX, x > bounds.minX {
                x = bounds.minX
                y += rowHeight + spacing
                rowHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}

// MARK: - Toggle row

/// A title and subtitle with a switch.
struct ToggleRow: View {
    let title: String
    var subtitle: String? = nil
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body).foregroundStyle(WTColor.textPrimary)
                if let subtitle {
                    Text(subtitle).font(.footnote).foregroundStyle(WTColor.textSecondary)
                }
            }
        }
        .tint(WTColor.orange)
    }
}

/// Thin divider that matches the glass cards.
struct WTDivider: View {
    var body: some View {
        Rectangle().fill(WTColor.border.opacity(0.7)).frame(height: 1)
    }
}
