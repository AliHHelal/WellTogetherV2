import SwiftUI

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Role gates for Feature 10 (same idea as Hussain's `.adminOnly()`).       │
// │  • `.staffOnly(.coach)`   — fitness coach only                           │
// │  • `.staffOnly(.advisor)` — advisor only                                 │
// │  • `.memberOnly()`        — the member's own inbox and messages          │
// │ The wrong role sees "Access denied" instead of any member data, even if  │
// │ the screen is opened from the Developer menu.                            │
// └──────────────────────────────────────────────────────────────────────────┘

/// Protects a screen: only the given role can see it.
private struct RoleGate: ViewModifier {
    let allowed: UserRole
    let message: String
    @Environment(SessionStore.self) private var session

    /// Shows the screen, or a message for everyone else.
    func body(content: Content) -> some View {
        if session.role == allowed {
            content
        } else {
            StaffAccessDeniedView(message: message)
        }
    }
}

/// Lets a screen use the protection in one line.
extension View {
    /// Shows this screen only to the staff role that owns `context`.
    func staffOnly(_ context: StaffContext) -> some View {
        modifier(RoleGate(allowed: context.role,
                          message: context == .coach
                            ? "Training reviews are only available to fitness coaches. Your role cannot widen its own access."
                            : "Nutrition and wellness reviews are only available to advisors. Your role cannot widen its own access."))
    }

    /// Shows this screen only to members (their own feedback inbox).
    func memberOnly() -> some View {
        modifier(RoleGate(allowed: .member,
                          message: "The feedback inbox belongs to members. Staff send feedback from their own dashboard."))
    }
}

/// Shown when someone without the right role opens a staff screen.
struct StaffAccessDeniedView: View {
    let message: String
    @Environment(Router.self) private var router

    var body: some View {
        WTScreen(title: "Access denied") {
            EmptyStateView(systemImage: "lock.shield.fill", title: "Access denied", message: message)
            SecondaryButton(title: "Go Back") { router.pop() }
        }
        .navigationBarBackButtonHidden(false)
    }
}
