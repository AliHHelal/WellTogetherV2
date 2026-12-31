import SwiftUI

/// Feature 11 · Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum AdminRoute: FeatureRoute {
    case dashboard
    case reportedContent
    case reportDetails(reportID: String)
    case userManagement
    case moderationHistory
    /// User Management with one account searched (from Report Details → View Reported User).
    case userAccount(userID: String)
    /// Moderation History filtered to one account (from User Management → View User Audit History).
    case userHistory(userID: String)

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .dashboard: AdminDashboardView()
        case .reportedContent: ReportedContentView()
        case .reportDetails(let reportID): ReportDetailsView(reportID: reportID)
        case .userManagement: UserManagementView()
        case .moderationHistory: ModerationHistoryView()
        case .userAccount(let userID): UserManagementView(focusUserID: userID)
        case .userHistory(let userID): ModerationHistoryView(filterUserID: userID)
        }
    }

    /// Example routes for the developer menu.
    static var samples: [AdminRoute] {
        [
            .dashboard,
            .reportedContent,
            .reportDetails(reportID: "rep-1"),
            .userManagement,
            .moderationHistory,
            .userAccount(userID: "u-hamad"),
            .userHistory(userID: "u-hamad"),
        ]
    }
}
