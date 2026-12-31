import SwiftUI

/// Feature 8 · Ali Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum AchievementRoute: FeatureRoute {
    case dashboard
    case badgeDetails(badgeID: String)
    case history
    case levels

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .dashboard: AchievementsDashboardView()
        case .badgeDetails(let badgeID): BadgeDetailsView(badgeID: badgeID)
        case .history: AchievementHistoryView()
        case .levels: AchievementLevelsView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [AchievementRoute] {
        [
            .dashboard,
            .badgeDetails(badgeID: "first_workout"),
            .history,
            .levels,
        ]
    }
}
