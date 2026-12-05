import SwiftUI

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Small pieces shared by Sayed's features (1 · 7 · 10).                    │
// │ Built only from Core components and WTColor / WTSpace / WTRadius.        │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Back pill on pushed screens only

/// The stack the signed-in user is currently looking at (read-only copy of the Router's own choice).
extension Router {
    func currentPath(for session: SessionStore) -> [Route] {
        switch session.phase {
        case .signedOut: return authPath
        case .ready(let role): return role == .member ? (tabPaths[selectedTab] ?? []) : staffPath
        }
    }
}

/// Shows the Figma back pill when this screen was pushed, and nothing when it is the root of its stack
/// (Welcome, the Social tab, the coach / advisor dashboards) — a root has no back destination.
private struct BackPillIfPushed: ViewModifier {
    let title: String
    let route: Route
    @Environment(Router.self) private var router
    @Environment(SessionStore.self) private var session

    func body(content: Content) -> some View {
        if router.currentPath(for: session).contains(route) {
            content.wtBackPill(title)
        } else {
            content
        }
    }
}

/// The same glass pill as `WTBackPill`, with a custom action (e.g. Post Details → back to its Group Feed).
private struct BackPillWithAction: ViewModifier {
    let title: String
    let action: () -> Void

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(action: action) {
                        HStack(spacing: 2) {
                            Image(systemName: "chevron.left").font(.footnote.weight(.semibold))
                            Text(title).font(.footnote.weight(.medium)).lineLimit(1)
                        }
                        .foregroundStyle(WTColor.textSecondary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .wtGlass(radius: 99)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Back to \(title)")
                }
            }
    }
}

extension View {
    /// Back pill only when the screen is not the root of its stack.
    func wtBackPillIfPushed(_ title: String, route: Route) -> some View {
        modifier(BackPillIfPushed(title: title, route: route))
    }

    /// Back pill with a custom destination.
    func wtBackPill(_ title: String, action: @escaping () -> Void) -> some View {
        modifier(BackPillWithAction(title: title, action: action))
    }
}

// MARK: - Choice rows (onboarding, report reasons, feedback categories)

/// Radio-style row. Selection uses GRAYSCALE emphasis (design document p. 22): a stronger border,
/// a filled dot and bold text — no colour is needed to tell which one is chosen.
struct ChoiceRow: View {
    let title: String
    var detail: String? = nil
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    Circle().strokeBorder(isSelected ? WTColor.textPrimary : WTColor.textMuted, lineWidth: 2)
                    if isSelected {
                        Circle().fill(WTColor.textPrimary).padding(5)
                    }
                }
                .frame(width: 22, height: 22)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(WTColor.textPrimary)
                    if let detail {
                        Text(detail).font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background(isSelected ? WTColor.surface2 : WTColor.surface1.opacity(0.6),
                        in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
                    .strokeBorder(isSelected ? WTColor.textPrimary.opacity(0.7) : WTColor.border, lineWidth: isSelected ? 1.5 : 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// "Step 1 of 2" with a lime progress bar (lime = progress).
struct StepIndicator: View {
    let step: Int
    let total: Int

    var body: some View {
        HStack(spacing: 12) {
            Text("Step \(step) of \(total)").wtSectionLabel()
            WTProgressBar(value: Double(step) / Double(max(total, 1)), height: 6)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Step \(step) of \(total)")
    }
}

/// Big check-in-a-circle used by the "sent" confirmation states (Forgot Password, Feedback Form).
struct ConfirmationHeader: View {
    let systemImage: String
    let title: String
    let message: String
    var tint: Color = WTColor.success

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 34, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 88, height: 88)
                .background(tint.opacity(0.16), in: Circle())
                .accessibilityHidden(true)
            Text(title).wtHeading()
            Text(message)
                .wtSecondaryText()
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, WTSpace.l)
        .accessibilityElement(children: .combine)
    }
}

/// Small pill with an icon, e.g. "Coach view: training data only".
struct InfoPill: View {
    let text: String
    var systemImage: String? = nil
    var tint: Color = WTColor.textSecondary

    var body: some View {
        HStack(spacing: 5) {
            if let systemImage { Image(systemName: systemImage).accessibilityHidden(true) }
            Text(text)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .frame(minHeight: 26)
        .background(tint.opacity(0.16), in: Capsule())
    }
}
