import SwiftUI

// Group Feed — Feature 6 · OWNER: Sayed Hadi
// Design: Figma "Group Feed" (16:2352) and "Leave Group (confirm)" (16:2413) · design document page 47.
//
// SPEC (design document, page 47):
//   The joined state of a group. Discussion posts keep author, time and
//   labelled actions visible.
//
// UI elements → what they do:
//   • Header / Back — Returns to group details → Group Details.
//   • Group header — Shows the name and member count; opens the member list →
//     Group Members.
//   • Write a Group Post button — Opens the composer with this group as the
//     audience → Create Post.
//   • Discussion post cards — Show author, time, text, likes and comments;
//     opening one → Post Details.
//   • Discussion actions — Like toggles in place; Comment and Share → Post
//     Details; Report → Post Details (report state).
//   • Group Information link — Shows guidelines and membership status → Group
//     Details.
//   • Leave Group button — Shows a confirmation: Leave → Community Discovery;
//     Stay → Group Feed.
//
// Posts come from CommunityStore (demo posts) and SocialStore (posts written with Create Post whose
// `groupID` is this group). Posts an admin removed (ModerationStore) are hidden. `myPostCount` is kept
// accurate here and the badge rules are re-checked when it changes ("Community Voice").

/// The screen with the group's posts.
struct GroupFeedView: View {
    let groupID: String

    @Environment(CommunityStore.self) private var community
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(ModerationStore.self) private var moderation
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @State private var showLeaveConfirm = false
    @State private var postToRemove: Post?

    var body: some View {
        Group {
            if let group = community.group(id: groupID) {
                content(group)
            } else {
                WTScreen(title: "Group Feed") {
                    EmptyStateView(systemImage: "person.3", title: "Group not found")
                }
            }
        }
        .wtBackPill("Group Details")
    }

    /// Members see the posts. Others see how to join.
    @ViewBuilder
    private func content(_ group: CommunityGroup) -> some View {
        let membership = community.membership(of: group.id)
        let isInside = membership == .member || membership == .host

        WTScreen(title: group.name) {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if isInside {
                    feed(group, membership: membership)
                } else {
                    LockedContentCard(title: "Join to see the discussion",
                                      message: group.isPrivate ? "Private groups unlock after the host approves your request."
                                                               : "Join this group to read and write posts.")
                    PrimaryButton(title: "Open Group Details") {
                        router.push(.community(.groupDetails(groupID: group.id)))
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isInside {
                WTBottomBar {
                    PrimaryButton(title: "Write a Group Post", systemImage: "square.and.pencil") {
                        router.push(.social(.createPost(draft: PostDraft(audience: .group, groupID: group.id))))
                    }
                    if membership == .member {
                        DestructiveButton(title: "Leave Group", systemImage: "rectangle.portrait.and.arrow.right") {
                            withAnimation(.easeOut(duration: 0.15)) { showLeaveConfirm = true }
                        }
                    }
                }
            }
        }
        .overlay {
            if let post = postToRemove {
                WTConfirmDialog(
                    title: "Remove this post?",
                    message: "It will no longer appear in \(group.name). Report it as well if it breaks the community guidelines.",
                    confirmTitle: "Remove",
                    onConfirm: {
                        community.removePost(post.id, from: group.id)
                        postToRemove = nil
                    },
                    onCancel: { postToRemove = nil })
            }
            if showLeaveConfirm {
                WTConfirmDialog(
                    title: "Leave this group?",
                    message: "You will stop seeing \(group.name) discussions. You can join again later\(group.isPrivate ? ", but a private group needs the host to approve you again" : "").",
                    confirmTitle: "Leave Group",
                    cancelTitle: "Stay",
                    onConfirm: {
                        showLeaveConfirm = false
                        community.leave(group.id)
                        router.confirm("You left the group")
                        env.refreshBadges()
                        router.popTo(.community(.discovery))
                    },
                    onCancel: { withAnimation(.easeOut(duration: 0.15)) { showLeaveConfirm = false } })
            }
        }
        .task { syncPostCount() }
        .onChange(of: social.posts.count) { _, _ in syncPostCount() }
    }

    // MARK: Feed

    /// The posts, without removed ones and blocked people.
    @ViewBuilder
    private func feed(_ group: CommunityGroup, membership: GroupMembership) -> some View {
        let posts = community.feed(for: group.id, socialPosts: social.posts)
            .filter { !moderation.isRemoved($0.id) && !blocks.isBlocked($0.authorID) }

        Button {
            router.push(.community(.groupMembers(groupID: group.id)))
        } label: {
            WTCard {
                HStack(spacing: 12) {
                    IconTile(systemName: "person.3.fill", tint: WTColor.blue)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.memberCountText).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                        HStack(spacing: 8) {
                            PrivacyPill(group: group)
                            MembershipPill(membership: membership)
                        }
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the member list")

        if posts.isEmpty {
            EmptyStateView(systemImage: "text.bubble", title: "No posts yet",
                           message: "Be the first to start a conversation in this group.")
        } else {
            ForEach(posts) { post in
                GroupPostCard(post: post, authorName: authorName(post.authorID),
                              onRemove: membership == .host && post.authorID != CommunityStore.meID ? { postToRemove = post } : nil)
            }
        }

        LinkButton(title: "Group Information", systemImage: "info.circle") {
            router.push(.community(.groupDetails(groupID: group.id)))
        }
        if membership == .host {
            Text("You are the host, so you can't leave. You can edit or delete the group from Group Information.")
                .font(.footnote).foregroundStyle(WTColor.textSecondary)
        }
    }

    private func authorName(_ id: String) -> String {
        id == CommunityStore.meID ? profile.profile.displayName : social.name(of: id)
    }

    /// Counts my group posts again, because a badge depends on it.
    private func syncPostCount() {
        let before = community.myPostCount
        community.syncMyPostCount(from: social.posts)
        if community.myPostCount != before { env.refreshBadges() }   // "Community Voice"
    }
}
