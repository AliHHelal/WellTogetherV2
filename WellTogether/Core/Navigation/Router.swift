import SwiftUI
import Observation

/// The five member tabs (Home, Workout, Nutrition, Social, Profile).
enum AppTab: String, CaseIterable, Identifiable, Hashable {
    case home, workout, nutrition, social, profile

    var id: String { rawValue }

    /// The name under the tab icon.
    var title: String {
        switch self {
        case .home: return "Home"
        case .workout: return "Workout"
        case .nutrition: return "Nutrition"
        case .social: return "Social"
        case .profile: return "Profile"
        }
    }

    /// The icon of the tab.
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

    /// The titles of the screens in the current stack, by depth (0 = the tab's first screen).
    /// `WTScreen` reports its title, so a back button always names the screen it really returns to.
    @ObservationIgnored private var titles: [AppTab?: [Int: String]] = [:]

    /// "Goal saved": a short message above the next screen after something worked.
    struct Confirmation: Equatable {
        let id = UUID()
        let text: String
    }
    private(set) var confirmation: Confirmation?

    /// Say that an action worked when its screen closes: `router.confirm("Goal saved"); router.pop()`.
    func confirm(_ text: String) { confirmation = Confirmation(text: text) }
    func clearConfirmation(_ old: Confirmation) {
        if confirmation == old { confirmation = nil }
    }

    private let session: SessionStore

    init(session: SessionStore) {
        self.session = session
    }

    // MARK: Navigation

    func push(_ route: Route) {
        mutate { $0.append(route) }
    }

    /// Goes back one screen.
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

    /// Connects a tab's NavigationStack with the router's list of open screens.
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
        titles = [:]
    }

    // MARK: Screen titles (for back buttons)

    /// nil = the signed-out or staff stack, which have no tabs.
    private var currentTab: AppTab? {
        if case .ready(.member) = session.phase { return selectedTab }
        return nil
    }

    /// How many screens are open in the part of the app now showing.
    private var depth: Int {
        switch session.phase {
        case .signedOut: return authPath.count
        case .loading: return 0
        case .ready(let role): return role == .member ? (tabPaths[selectedTab] ?? []).count : staffPath.count
        }
    }

    func report(title: String) {
        titles[currentTab, default: [:]][depth] = title
    }

    /// The title of the screen under the current one. A tab's first screen is called by the tab's name ("Home").
    var previousTitle: String? {
        if depth == 1, let currentTab { return currentTab.title }
        return titles[currentTab]?[depth - 1]
    }

    // MARK: Private

    /// Changes the right list of screens: login, the selected member tab, or the staff area.
    private func mutate(_ change: (inout [Route]) -> Void) {
        switch session.phase {
        case .signedOut:
            change(&authPath)
            forgetTitles(from: authPath.count)
        case .loading:
            break
        case .ready(let role):
            if role == .member {
                var path = tabPaths[selectedTab] ?? []
                change(&path)
                tabPaths[selectedTab] = path
                forgetTitles(from: path.count)
            } else {
                change(&staffPath)
                forgetTitles(from: staffPath.count)
            }
        }
    }

    /// The new top screen reports its own title when it appears.
    private func forgetTitles(from depth: Int) {
        titles[currentTab] = titles[currentTab]?.filter { $0.key < depth }
    }
}
