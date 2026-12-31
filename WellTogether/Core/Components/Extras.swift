import SwiftUI
import UIKit

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Small shared pieces taken from the hi-fi Figma file:                     │
// │   • WTBackPill      — the glass "‹ Home Dashboard" pill at the top        │
// │   • StatusPill      — "UNLOCKED", "STARTED 1 OCT", "30 MIN" …             │
// │   • RowActionButton — full-width Accept / Decline / Add as Friend         │
// │   • WTConfirmDialog — the glass "Log out?" dialog                         │
// │   • CheckRow        — checkbox row (equipment)                            │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Back pill

/// Replaces the system back button with the glass pill used in the design.
///
///     WTScreen(title: "Wellness Goals") { … }
///         .wtBackPill("Home Dashboard")
///
/// The swipe-back gesture keeps working (see `UINavigationController` extension below).
/// The label is the title of the screen it returns to, or `title` when that is not known.
struct WTBackPill: ViewModifier {
    let title: String
    /// nil = go back one screen.
    var action: (() -> Void)? = nil
    @Environment(Router.self) private var router
    @State private var previousTitle: String?

    /// Known before the first draw, because the bar doesn't resize a button whose text changes later.
    /// Long titles become "Back", so the text always fits.
    private var label: String {
        let name = previousTitle ?? router.previousTitle ?? title
        return name.count <= 24 ? name : "Back"
    }

    /// Hides the system back button and shows the app's own pill in its place.
    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .onAppear { previousTitle = router.previousTitle ?? previousTitle }
            .toolbar {
                #if compiler(>=6.2)
                // iOS 26 draws its own round glass behind bar buttons. The pill already has one.
                ToolbarItem(placement: .topBarLeading) { pill }
                    .sharedBackgroundVisibility(.hidden)
                #else
                ToolbarItem(placement: .topBarLeading) { pill }
                #endif
            }
    }

    /// The back pill: an arrow and the name of the screen it returns to.
    private var pill: some View {
        Button {
            if let action { action() } else { router.pop() }
        } label: {
            HStack(spacing: 2) {
                Image(systemName: "chevron.left").font(.footnote.weight(.semibold))
                Text(label).font(.footnote.weight(.medium)).lineLimit(1)
            }
            .fixedSize()   // the bar may not squeeze the text away
            .foregroundStyle(WTColor.textSecondary)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .wtGlass(radius: 99)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label == "Back" ? "Back" : "Back to \(label)")
    }
}

/// Lets any screen add the back pill in one line.
extension View {
    /// Glass back pill in the navigation bar.
    func wtBackPill(_ title: String) -> some View {
        modifier(WTBackPill(title: title))
    }

    /// The same pill for a screen that asks something first ("Discard your changes?").
    func wtBackPill(_ title: String, action: @escaping () -> Void) -> some View {
        modifier(WTBackPill(title: title, action: action))
    }
}

/// Hiding the system back button also disables the edge-swipe; this brings it back.
extension UINavigationController: @retroactive UIGestureRecognizerDelegate {
    open override func viewDidLoad() {
        super.viewDidLoad()
        interactivePopGestureRecognizer?.delegate = self
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        viewControllers.count > 1
    }
}

// MARK: - Status pill

/// Small uppercase pill: "UNLOCKED", "BUILD STRENGTH", "30 MIN".
struct StatusPill: View {
    let text: String
    var tint: Color = WTColor.textSecondary

    var body: some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .frame(minHeight: 24)
            .background(tint.opacity(0.16), in: Capsule())
    }
}

// MARK: - Row action button

/// Full-width button for list rows (Accept / Decline / Add as Friend / Cancel Request).
struct RowActionButton: View {
    enum Style { case filled, outlined }

    let title: String
    var style: Style = .outlined
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(style == .filled ? WTColor.onAccent : WTColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background {
                    if style == .filled {
                        RoundedRectangle(cornerRadius: WTRadius.chip + 2, style: .continuous)
                            .fill(WTColor.orange.opacity(isEnabled ? 1 : 0.35))
                    } else {
                        RoundedRectangle(cornerRadius: WTRadius.chip + 2, style: .continuous)
                            .fill(WTColor.surface2.opacity(0.7))
                            .overlay(RoundedRectangle(cornerRadius: WTRadius.chip + 2, style: .continuous)
                                .strokeBorder(WTColor.border, lineWidth: 1))
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
    }
}

// MARK: - Confirm dialog

/// The glass confirmation card from the design ("Log out?").
///
///     .overlay { if showConfirm { WTConfirmDialog(title: …, message: …, confirmTitle: …, onConfirm: …, onCancel: …) } }
struct WTConfirmDialog: View {
    let title: String
    let message: String
    let confirmTitle: String
    var cancelTitle: String = "Cancel"
    let onConfirm: () -> Void
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .onTapGesture(perform: onCancel)

            VStack(alignment: .leading, spacing: 12) {
                Text(title)
                    .font(.system(.title2, weight: .heavy))
                    .fontWidth(.condensed)
                    .foregroundStyle(WTColor.textPrimary)
                Text(message)
                    .wtSecondaryText()
                    .fixedSize(horizontal: false, vertical: true)
                PrimaryButton(title: confirmTitle, action: onConfirm)
                    .padding(.top, 4)
                SecondaryButton(title: cancelTitle, action: onCancel)
            }
            .padding(20)
            .frame(maxWidth: 420)
            .wtGlass(radius: 26)
            .padding(.horizontal, 28)
        }
        .transition(.opacity)
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Checkbox row

/// A row with a check mark, used in lists of choices.
struct CheckRow: View {
    let title: String
    let isChecked: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: isChecked ? "checkmark.square.fill" : "square")
                    .font(.title3)
                    .foregroundStyle(isChecked ? WTColor.orange : WTColor.textMuted)
                Text(title).font(.body).foregroundStyle(WTColor.textPrimary)
                Spacer(minLength: 0)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }
}

// MARK: - Date helpers used by several screens

/// Date helpers shared by the screens.
extension Date {
    private static let compactDayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE d"
        return f
    }()

    private static let dayMonthFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "d MMM"
        return f
    }()

    /// "Wed 14"
    var compactDay: String { Date.compactDayFormatter.string(from: self) }
    /// "12 Oct"
    var dayMonth: String { Date.dayMonthFormatter.string(from: self) }
}
