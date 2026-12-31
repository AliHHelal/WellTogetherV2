import SwiftUI

/// Feature 9 · Ali Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum RecommendationRoute: FeatureRoute {
    case dashboard
    case questionnaire
    case details(recommendationID: String)
    case assistant(contextID: String?)
    case weeklyReview

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .dashboard: RecommendationsDashboardView()
        case .questionnaire: PersonalizationQuestionnaireView()
        case .details(let recommendationID): RecommendationDetailsView(recommendationID: recommendationID)
        case .assistant(let contextID): AIAssistantView(contextID: contextID)
        case .weeklyReview: WeeklyReviewView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [RecommendationRoute] {
        [
            .dashboard,
            .questionnaire,
            .details(recommendationID: "rec-workout-main"),
            .assistant(contextID: nil),
            .weeklyReview,
        ]
    }
}
