import SwiftUI

/// Feature 7 · Sayed Hadi — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum SocialRoute: FeatureRoute {
    case feed(filterAuthorID: String?)
    case createPost(draft: PostDraft)
    case postDetails(postID: String)
    /// Post Details opened with the report dialog showing (Figma "Post Details (report)").
    case reportPost(postID: String)
    case publicProfile(userID: String)
    case friendsList
    case editPost(postID: String)
    case blockedMembers

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .feed(let filterAuthorID): SocialFeedView(filterAuthorID: filterAuthorID)
        case .createPost(let draft): CreatePostView(draft: draft)
        case .postDetails(let postID): PostDetailsView(postID: postID)
        case .reportPost(let postID): PostDetailsView(postID: postID, startsWithReport: true)
        case .publicProfile(let userID): PublicProfileView(userID: userID)
        case .friendsList: FriendsListView()
        case .editPost(let postID): EditPostView(postID: postID)
        case .blockedMembers: BlockedMembersView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [SocialRoute] {
        [
            .feed(filterAuthorID: nil),
            .feed(filterAuthorID: "u-layla"),
            .createPost(draft: PostDraft()),
            .createPost(draft: PostDraft(audience: .group, groupID: "grp-1")),
            .postDetails(postID: "post-4"),
            .reportPost(postID: "post-4"),
            .postDetails(postID: "gp-2"),
            .publicProfile(userID: "u-layla"),
            .friendsList,
            .blockedMembers,
        ]
    }
}
