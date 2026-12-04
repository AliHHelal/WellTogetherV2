import SwiftUI

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Admin-only gate.  OWNER: Hussain Ibrahim (Feature 11)                    │
// │ Every admin screen ends with `.adminOnly()`. If the signed-in role is    │
// │ not admin (for example someone jumps here from the Developer menu while  │
// │ signed in as a member) the screen shows "Admin access only" instead of   │
// │ any moderation data.                                                     │
// └──────────────────────────────────────────────────────────────────────────┘

private struct AdminOnlyModifier: ViewModifier {
    @Environment(SessionStore.self) private var session

    func body(content: Content) -> some View {
        if session.role == .admin {
            content
        } else {
            AdminAccessDeniedView()
        }
    }
}

extension View {
    /// Shows this screen to admins only.
    func adminOnly() -> some View {
        modifier(AdminOnlyModifier())
    }
}

struct AdminAccessDeniedView: View {
    @Environment(Router.self) private var router

    var body: some View {
        WTScreen(title: "Admin Only") {
            EmptyStateView(systemImage: "lock.shield.fill",
                           title: "Admin access only",
                           message: "Moderation tools are only available to accounts with the admin role.")
            SecondaryButton(title: "Go Back") { router.pop() }
        }
        .navigationBarBackButtonHidden(false)
    }
}
