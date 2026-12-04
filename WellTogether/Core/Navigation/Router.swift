import SwiftUI
import Observation

/// The five member tabs (Home, Workout, Nutrition, Social, Profile).
enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home, workout, nutrition, social, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Home"
        case .workout: return "Workout"
        case .nutrition: return "Nutrition"
        case .social: return "Social"
        case .profile: return "Profile"
        }
    }

    var symbol: String {
        switch self {
        case .home: return "house.fill"
        case .workout: return "dumbbell.fill"
        case .nutrition: return "fork.knife"
        case .social: return "person.2.fill"
        case .profile: return "person.fill"
        }
    }
}

/// App-wide navigation. Inject with `@Environment(Router.self) private var router`.
///
///     router.push(.wellness(.createGoal))      // go forward
///     router.pop()                              // back one screen
///     router.popTo(.wellness(.goalsDashboard))  // back to a screen already in the stack
///     router.openTab(.workout)                  // jump to a tab's root screen
///
/// Members get one navigation stack per tab (so the bottom tab bar stays visible on every screen,
/// as the design document requires). Coaches / advisors / admins use a single staff stack with no tabs.
@Observable
final class Router {
    var selectedTab: AppTab = .home
    var tabPaths: [AppTab: [Route]] = [:]
    var authPath: [Route] = []
    var staffPath: [Route] = []

    private let session: SessionStore

    init(session: SessionStore) {
        self.session = session
    }

    // MARK: Navigation

    func push(_ route: Route) {
        mutate { $0.append(route) }
    }

    func pop() {
        mutate { path in
            if !path.isEmpty { path.removeLast() }
        }
    }

    func popToRoot() {
        mutate { $0.removeAll() }
    }

    /// Go back to `route` if it is already in the current stack; otherwise push it.
    func popTo(_ route: Route) {
        mutate { path in
            if let index = path.lastIndex(of: route) {
                path.removeSubrange((index + 1)...)
            } else {
                path.append(route)
            }
        }
    }

    /// Switch to a tab and show its root screen (clears that tab's stack).
    func openTab(_ tab: AppTab) {
        tabPaths[tab] = []
        selectedTab = tab
    }

    func binding(for tab: AppTab) -> Binding<[Route]> {
        Binding(
            get: { self.tabPaths[tab] ?? [] },
            set: { self.tabPaths[tab] = $0 }
        )
    }

    /// Clears every stack (used when the signed-in user changes).
    func reset() {
        selectedTab = .home
        tabPaths = [:]
        authPath = []
        staffPath = []
    }

    // MARK: Private

    private func mutate(_ change: (inout [Route]) -> Void) {
        switch session.phase {
        case .signedOut:
            change(&authPath)
        case .ready(let role):
            if role == .member {
                var path = tabPaths[selectedTab] ?? []
                change(&path)
                tabPaths[selectedTab] = path
            } else {
                change(&staffPath)
            }
        }
    }
}
