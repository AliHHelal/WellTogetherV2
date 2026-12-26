import SwiftUI

// Small reusable pieces for the Community Groups screens (Feature 6 · Sayed Hadi).

/// "Public" / "Private" pill with a lock or globe icon, so privacy is never shown by colour alone.
struct PrivacyPill: View {
    let group: CommunityGroup

    var body: some View {
        Label(group.privacyLabel, systemImage: group.privacySymbol)
            .font(.caption2.weight(.bold))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(group.isPrivate ? WTColor.orangeText : WTColor.textSecondary)
            .padding(.horizontal, 10)
            .frame(minHeight: 24)
            .background((group.isPrivate ? WTColor.orange : WTColor.textSecondary).opacity(0.16), in: Capsule())
    }
}

/// The membership pill: HOST · JOINED · REQUESTED.
struct MembershipPill: View {
    let membership: GroupMembership

    var body: some View {
        switch membership {
        case .host: StatusPill(text: "Host", tint: WTColor.limeText)
        case .member: StatusPill(text: "Joined", tint: WTColor.limeText)
        case .pending: StatusPill(text: "Requested", tint: WTColor.textSecondary)
        case .none: EmptyView()
        }
    }
}

/// Name · category · privacy · member count. Used at the top of Details, Feed and Members.
struct GroupHeaderCard: View {
    let group: CommunityGroup
    var membership: GroupMembership = .none

    var body: some View {
        WTCard {
            HStack(alignment: .top, spacing: 14) {
                PictureTile(url: group.imageURL, systemName: "person.3.fill", tint: WTColor.blue, size: 64)
                VStack(alignment: .leading, spacing: 6) {
                    Text(group.name).wtHeading()
                    Text("\(group.category) · \(group.memberCountText)").wtSecondaryText()
                    HStack(spacing: 8) {
                        PrivacyPill(group: group)
                        MembershipPill(membership: membership)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A person's avatar for group screens ("me" is not in the people directory).
struct GroupPersonAvatar: View {
    let id: String
    let name: String
    var size: CGFloat = 40

    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile

    var body: some View {
        PersonAvatar(member: SocialNames(social: social, profile: profile).member(id), size: size)
    }
}

/// A locked placeholder for private-group content that only members can see.
struct LockedContentCard: View {
    let title: String
    let message: String

    var body: some View {
        WTCard {
            HStack(spacing: 12) {
                IconTile(systemName: "lock.fill", tint: WTColor.textSecondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    Text(message).wtSecondaryText()
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One discussion post with labelled actions: Like · Comment · Share · Report.
struct GroupPostCard: View {
    let post: Post
    let authorName: String
    /// Only set for the group's host.
    var onRemove: (() -> Void)? = nil

    @Environment(BlockStore.self) private var blocks
    @Environment(ModerationStore.self) private var moderation
    @Environment(SocialStore.self) private var social
    @Environment(CommunityStore.self) private var community
    @Environment(Router.self) private var router

    private var isMine: Bool { post.authorID == CommunityStore.meID }
    // Same rules as Post Details, so both screens show the same numbers.
    private var ownedBySocial: Bool { social.post(id: post.id) != nil }
    private var liked: Bool { ownedBySocial ? post.likedByMe : community.isLiked(post) }
    private var likeCount: Int { ownedBySocial ? post.likeCount : community.likeCount(post) }
    private var commentCount: Int {
        social.comments(for: post).filter { !moderation.isRemoved($0.id) && !blocks.isBlocked($0.authorID) }.count
    }

    var body: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                Button {
                    router.push(.social(.postDetails(postID: post.id)))
                } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 10) {
                            GroupPersonAvatar(id: post.authorID, name: authorName)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(isMine ? "\(authorName) (you)" : authorName)
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                                Text(post.date.relativeText).font(.footnote).foregroundStyle(WTColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        Text(post.text)
                            .font(.body).foregroundStyle(WTColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the post")

                if let url = post.imageURL { PostPhoto(url: url, authorName: authorName) }
                AttachedWorkoutCard(post: post)
                if let badgeID = post.attachedBadgeID { AttachedBadgeRow(badgeID: badgeID) }

                WTDivider()

                FlowLayout(spacing: 6) {
                    actionButton(liked ? "Liked" : "Like", count: likeCount,
                                 systemImage: liked ? "heart.fill" : "heart",
                                 tint: liked ? WTColor.orangeText : WTColor.textSecondary) {
                        if ownedBySocial { social.toggleLike(post.id) } else { community.toggleLike(post) }
                    }
                    .accessibilityAddTraits(liked ? .isSelected : [])

                    actionButton("Comment", count: commentCount, systemImage: "bubble.left") {
                        router.push(.social(.postDetails(postID: post.id)))
                    }
                    actionButton("Share", count: nil, systemImage: "square.and.arrow.up") {
                        router.push(.social(.postDetails(postID: post.id)))
                    }
                    if !isMine {
                        actionButton("Report", count: nil, systemImage: "flag") {
                            router.push(.social(.reportPost(postID: post.id)))   // report state lives on Post Details
                        }
                    }
                    if let onRemove {
                        actionButton("Remove", count: nil, systemImage: "trash", tint: WTColor.error, action: onRemove)
                    }
                }
            }
        }
    }

    private func actionButton(_ title: String, count: Int?, systemImage: String,
                              tint: Color = WTColor.textSecondary, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                Text(title)
                if let count, count > 0 { Text("\(count)") }
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(tint)
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
