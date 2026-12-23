import SwiftUI

/// Feature 3 · Amjad Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum WellnessRoute: FeatureRoute {
    case goalsDashboard
    case createGoal
    case dailyCheckIn
    case goalProgress(goalID: String)

    @ViewBuilder var destination: some View {
        switch self {
        case .goalsDashboard: GoalsDashboardView()
        case .createGoal: CreateGoalView()
        case .dailyCheckIn: DailyCheckInView()
        case .goalProgress(let goalID): GoalProgressView(goalID: goalID)
        }
    }

    static var samples: [WellnessRoute] {
        [
            .goalsDashboard,
            .createGoal,
            .dailyCheckIn,
            .goalProgress(goalID: "goal-water"),
        ]
    }
}
