import SwiftUI

/// The member shell: five bottom tabs, each with its own NavigationStack.
struct MemberTabView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router

        TabView(selection: $router.selectedTab) {
            ForEach(AppTab.allCases) { tab in
                NavigationStack(path: router.binding(for: tab)) {
                    root(for: tab)
                        .navigationDestination(for: Route.self) { route in
                            RouteView(route: route)
                        }
                }
                .tabItem { Label(tab.title, systemImage: tab.symbol) }
                .tag(tab)
            }
        }
        .tint(WTColor.orange)
    }

    /// The first screen of each tab.
    @ViewBuilder
    private func root(for tab: AppTab) -> some View {
        switch tab {
        case .home: HomeDashboardView()             // Feature 12 · Ali
        case .workout: WorkoutDashboardView()       // Feature 2  · Amjad
        case .nutrition: NutritionDashboardView()   // Feature 4  · Amjad
        case .social: SocialFeedView()              // Feature 7  · Sayed
        case .profile: MyProfileView()              // Feature 12 · Ali
        }
    }
}

/// Shell for Coach / Advisor / Admin: one stack, no bottom tabs.
struct StaffRootView<Root: View>: View {
    @Environment(Router.self) private var router
    let root: Root

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.staffPath) {
            root
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                }
        }
        .tint(WTColor.orange)
    }
}

/// Shell for the signed-out flow (Welcome → Login / Sign Up → Onboarding).
struct AuthFlowView: View {
    @Environment(Router.self) private var router

    var body: some View {
        @Bindable var router = router

        NavigationStack(path: $router.authPath) {
            WelcomeView()
                .navigationDestination(for: Route.self) { route in
                    RouteView(route: route)
                }
        }
        .tint(WTColor.orange)
    }
}
