import SwiftUI

/// Feature 12 · Ali Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum SharedRoute: FeatureRoute {
    case home
    case notifications
    case myProfile
    case editProfile
    case settings
    case progressAnalytics
    case searchUsers
    case friendRequests
    case devMenu
    case account
    case changeEmail
    case changePassword
    case deleteAccount
    case trends

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .home: HomeDashboardView()
        case .notifications: NotificationsView()
        case .myProfile: MyProfileView()
        case .editProfile: EditProfileView()
        case .settings: SettingsView()
        case .progressAnalytics: ProgressAnalyticsView()
        case .searchUsers: SearchUsersView()
        case .friendRequests: FriendRequestsView()
        case .devMenu: DevMenuView()
        case .account: AccountView()
        case .changeEmail: ChangeEmailView()
        case .changePassword: ChangePasswordView()
        case .deleteAccount: DeleteAccountView()
        case .trends: TrendsView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [SharedRoute] {
        [
            .home,
            .notifications,
            .myProfile,
            .editProfile,
            .settings,
            .progressAnalytics,
            .searchUsers,
            .friendRequests,
            .devMenu,
            .account,
            .changeEmail,
            .changePassword,
            .deleteAccount,
            .trends,
        ]
    }
}
