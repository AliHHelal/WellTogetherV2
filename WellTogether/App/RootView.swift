import SwiftUI

/// Chooses what the user sees: the auth flow, or the dashboard for their assigned role.
///
///   signed out      → Welcome → Login / Sign Up → Onboarding
///   member          → five-tab shell, starting on Home
///   fitness coach   → Fitness Coach Dashboard
///   advisor         → Advisor Dashboard
///   admin           → Admin Dashboard (no bottom tabs)
struct RootView: View {
    @Environment(SessionStore.self) private var session
    @Environment(Router.self) private var router
    @Environment(AppEnvironment.self) private var env

    var body: some View {
        Group {
            switch session.phase {
            case .signedOut:
                AuthFlowView()
            case .ready(let role):
                switch role {
                case .member:
                    MemberTabView()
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
                // Logging out lands on Login (design doc: Settings → Log Out → Login).
                router.authPath = [.auth(.login)]
            }
        }
        .task {
            env.refreshBadges()
        }
    }
}
