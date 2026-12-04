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
        }
    }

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
        ]
    }
}
