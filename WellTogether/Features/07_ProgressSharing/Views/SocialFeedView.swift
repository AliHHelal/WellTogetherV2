import SwiftUI

// Social Feed — Feature 7
// OWNER: Sayed Hadi
// Design: Figma "Social Feed_Sayed_202401416".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 50):
//   Friends' updates and member progress posts. A workout post card uses the
//   same saved session shown in Workout History.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Feed filter — Filters the feed in place; the Communities shortcut →
//     Community Discovery.
//   • Share Your Progress button — Opens a blank composer with an optional
//     saved-workout attachment → Create Post.
//   • Post card — Shows author, time, text and an attached workout summary;
//     opening it → Post Details.
//   • Post actions — Like toggles locally; Comment → Post Details; Share →
//     Create Post; Report → Post Details (report dialog).
//   • Author name — Opens that member's public profile → Public User Profile.
//   • Friends & requests link — Opens friends; requests are linked from that
//     screen → Friends List.

/// The filters above the posts.
private enum FeedFilter: String, CaseIterable, Hashable {
    case all = "All"
    case friends = "Friends"
    case groups = "Groups"
}

/// The first screen of the Social tab.
struct SocialFeedView: View {
    var filterAuthorID: String? = nil

    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(ModerationStore.self) private var moderation
    @Environment(CommunityStore.self) private var community
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @State private var filter: FeedFilter = .all

    var body: some View {
        Group {
            if let authorID = filterAuthorID {
                authorFeed(authorID)
            } else {
                mainFeed
            }
        }
        .wtBackPillIfPushed(filterAuthorID == nil ? "Back" : "Profile",
                            route: .social(.feed(filterAuthorID: filterAuthorID)))
    }

    // MARK: Main feed (Social tab)

    /// The filters, the links and the posts.
    private var mainFeed: some View {
        let posts = visiblePosts()

        return WTScreen(title: "Social") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: FeedFilter.allCases, selection: $filter) { $0.rawValue }

                // One full-width row each on iPhone, side by side on iPad.
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 280), spacing: 12)], spacing: 12) {
                    NavRow(systemImage: "person.3.fill", tint: WTColor.blue, title: "Communities",
                           subtitle: "Find groups") { router.push(.community(.discovery)) }
                    NavRow(systemImage: "person.crop.circle.badge.plus", tint: WTColor.blue, title: "Friends",
                           subtitle: friendsSubtitle) { router.push(.social(.friendsList)) }
                }

                PrimaryButton(title: "Share Your Progress", systemImage: "square.and.pencil") {
                    router.push(.social(.createPost(draft: PostDraft())))
                }

                if filter == .groups {
                    groupsList
                } else if posts.isEmpty {
                    EmptyStateView(systemImage: "text.bubble",
                                   title: "No posts yet",
                                   message: filter == .friends
                                       ? "When your friends share progress, it shows up here."
                                       : "Share your first update or add friends to see theirs.")
                } else {
                    ForEach(posts) { post in
                        PostCard(post: post)
                    }
                }
            }
        }
    }

    /// The number of waiting requests, or else the number of friends.
    private var friendsSubtitle: String {
        let pending = social.incomingRequests.filter { !blocks.isBlocked($0.memberID) }.count
        if pending > 0 { return pending == 1 ? "1 request" : "\(pending) requests" }
        let count = social.friendIDs.count
        return count == 1 ? "1 friend" : "\(count) friends"
    }

    /// The posts of the chosen filter, without removed ones and blocked people.
    private func visiblePosts() -> [Post] {
        let all = social.feed(isHidden: moderation.isRemoved).filter { !blocks.isBlocked($0.authorID) }
        switch filter {
        case .all: return all
        case .friends: return all.filter { social.friendIDs.contains($0.authorID) }
        case .groups: return []
        }
    }

    /// Group posts never appear in the main feed — this lists the member's groups instead.
    @ViewBuilder
    private var groupsList: some View {
        let joined = community.groups.filter { community.isMember($0.id) }
        Text("Group posts stay inside each group. Open a group to read and write in its feed.")
            .font(.footnote)
            .foregroundStyle(WTColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
        if joined.isEmpty {
            EmptyStateView(systemImage: "person.3", title: "No groups yet",
                           message: "Join a community to see its discussions.")
            SecondaryButton(title: "Browse Communities") { router.push(.community(.discovery)) }
        } else {
            ForEach(joined) { group in
                NavRow(systemImage: "person.3.fill", tint: WTColor.blue, title: group.name,
                       subtitle: "\(group.category) · \(group.memberCountText)") {
                    router.push(.community(.groupFeed(groupID: group.id)))
                }
            }
        }
    }

    // MARK: One member's shared posts ("View Shared Posts")

    /// The posts of one person only.
    private func authorFeed(_ authorID: String) -> some View {
        let names = SocialNames(social: social, profile: profile)
        let posts = blocks.isBlocked(authorID) ? [] : social.feed(filterAuthorID: authorID, isHidden: moderation.isRemoved)

        return WTScreen(title: "Shared Posts", subtitle: names.name(authorID)) {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if authorID != SocialStore.meID && social.status(for: authorID) != .friends {
                    InlineMessage(text: "You see public posts only. Friends also see posts shared with friends.", kind: .info)
                }
                if posts.isEmpty {
                    EmptyStateView(systemImage: "text.bubble", title: "No posts yet",
                                   message: "\(names.name(authorID)) has not shared anything you can see.")
                } else {
                    ForEach(posts) { post in
                        PostCard(post: post)
                    }
                }
            }
        }
    }
}
