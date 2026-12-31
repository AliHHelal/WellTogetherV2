import SwiftUI

/// Feature 6 · Sayed Hadi — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum CommunityRoute: FeatureRoute {
    case discovery
    case groupDetails(groupID: String)
    case groupFeed(groupID: String)
    case createGroup
    case groupMembers(groupID: String)
    case editGroup(groupID: String)

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .discovery: CommunityDiscoveryView()
        case .groupDetails(let groupID): GroupDetailsView(groupID: groupID)
        case .groupFeed(let groupID): GroupFeedView(groupID: groupID)
        case .createGroup: CreateGroupView()
        case .groupMembers(let groupID): GroupMembersView(groupID: groupID)
        case .editGroup(let groupID): CreateGroupView(groupID: groupID)
        }
    }

    /// Example routes for the developer menu.
    static var samples: [CommunityRoute] {
        [
            .discovery,
            .groupDetails(groupID: "grp-1"),
            .groupFeed(groupID: "grp-1"),
            .createGroup,
            .groupMembers(groupID: "grp-1"),
        ]
    }
}
