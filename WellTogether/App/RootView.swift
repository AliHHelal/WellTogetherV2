import SwiftUI

/// Chooses what the user sees: the auth flow, or the dashboard for their assigned role.
///
///   signed out      → Welcome → Login / Sign Up → Onboarding
///   member          → five-tab shell, starting on Home (or Account Suspended while a suspension runs)
///   fitness coach   → Fitness Coach Dashboard
///   advisor         → Advisor Dashboard
///   admin           → Admin Dashboard (no bottom tabs)
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @Environment(AppEnvironment.self) private var env
    @Environment(ModerationStore.self) private var moderation

    var body: some View {
        Group {
            switch session.phase {
            case .signedOut:
                AuthFlowView()
            case .ready(let role):
                switch role {
                case .member:
                    if let until = moderation.activeSuspension(for: SocialStore.meID) {
                        SuspendedAccountView(until: until)
                    } else {
                        MemberTabView()
                    }
                case .fitnessCoach:
                    StaffRootView(root: FitnessCoachDashboardView())
                case .advisor:
                    StaffRootView(root: AdvisorDashboardView())
                case .admin:
                    StaffRootView(root: AdminDashboardView())
                }
            }
        }
        .onChange(of: session.phase) { _, newPhase in
            router.reset()
            if newPhase == .signedOut {
                env.recommendations.clearConversation()   // the next person must not see this chat
                // Logging out lands on Login (design doc: Settings → Log Out → Login).
                router.authPath = [.auth(.login)]
            }
        }
        .task {
            env.refreshBadges()
        }
    }
}
