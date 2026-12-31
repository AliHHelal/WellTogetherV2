import SwiftUI

/// Feature 10 · Sayed Hadi — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum FeedbackRoute: FeatureRoute {
    case inbox
    case details(feedbackID: String)
    case coachDashboard
    case advisorDashboard
    case memberProgress(memberID: String, context: StaffContext)
    case feedbackForm(memberID: String, context: StaffContext)
    case sentMessage(feedbackID: String, context: StaffContext)
    case coachPlan(memberID: String)
    case advisorTargets(memberID: String)

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .inbox: FeedbackInboxView()
        case .details(let feedbackID): FeedbackDetailsView(feedbackID: feedbackID)
        case .coachDashboard: FitnessCoachDashboardView()
        case .advisorDashboard: AdvisorDashboardView()
        case .memberProgress(let memberID, let context): MemberProgressView(memberID: memberID, context: context)
        case .feedbackForm(let memberID, let context): FeedbackFormView(memberID: memberID, context: context)
        case .sentMessage(let feedbackID, let context): SentFeedbackView(feedbackID: feedbackID, context: context)
        case .coachPlan(let memberID): CoachPlanView(memberID: memberID)
        case .advisorTargets(let memberID): AdvisorTargetsView(memberID: memberID)
        }
    }

    /// Example routes for the developer menu.
    static var samples: [FeedbackRoute] {
        [
            .inbox,
            .details(feedbackID: "fb-1"),
            .details(feedbackID: "fb-2"),
            .coachDashboard,
            .advisorDashboard,
            .memberProgress(memberID: SocialStore.meID, context: .coach),
            .memberProgress(memberID: SocialStore.meID, context: .advisor),
            .feedbackForm(memberID: SocialStore.meID, context: .coach),
            .feedbackForm(memberID: SocialStore.meID, context: .advisor),
            .sentMessage(feedbackID: "fb-1", context: .coach),
            .coachPlan(memberID: SocialStore.meID),
            .advisorTargets(memberID: SocialStore.meID),
        ]
    }
}
