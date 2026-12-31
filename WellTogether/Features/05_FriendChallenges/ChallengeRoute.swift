import SwiftUI

/// Feature 5 · Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum ChallengeRoute: FeatureRoute {
    case dashboard
    case create
    case discover
    case edit(challengeID: String)
    case inviteFriends(challengeID: String?)
    case details(challengeID: String)
    case leaderboard(challengeID: String)
    case results(challengeID: String)

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .dashboard: ChallengesDashboardView()
        case .create: CreateChallengeView()
        case .discover: FindChallengesView()
        case .edit(let challengeID): CreateChallengeView(challengeID: challengeID)
        case .inviteFriends(let challengeID): InviteFriendsView(challengeID: challengeID)
        case .details(let challengeID): ChallengeDetailsView(challengeID: challengeID)
        case .leaderboard(let challengeID): ChallengeLeaderboardView(challengeID: challengeID)
        case .results(let challengeID): ChallengeResultsView(challengeID: challengeID)
        }
    }

    /// Example routes for the developer menu.
    static var samples: [ChallengeRoute] {
        [
            .dashboard,
            .create,
            .discover,
            .edit(challengeID: "ch-4"),
            .inviteFriends(challengeID: "ch-1"),
            .details(challengeID: "ch-1"),
            .leaderboard(challengeID: "ch-1"),
            .results(challengeID: "ch-1"),
        ]
    }
}
