import SwiftUI

// Post Details — Feature 7
// OWNER: Sayed Hadi
// Design: Figma "Post Details", "(comment added)", "(report)" and "(reported)".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 52):
//   An expanded post with comments and a report route. If opened from a
//   community, Back returns to that Group Feed.
//
// UI elements → what they do:
//   • Header / Back — Returns to the feed → Social Feed / Group Feed.
//   • Author row — Opens the author's profile → Public User Profile (own post
//     → My Profile).
//   • Post text and attached — Shows the update and its workout metrics.
//   • workout Post actions — Like toggles locally; Share → Create Post; Report
//     opens a reason and confirmation state.
//   • Comments list — Shows existing comments; author names → Public User
//     Profile.
//   • Add a comment field — Enter a reply; blank comments are blocked.
//   • Send Comment button — Adds the reply and updates the comment count →
//     Post Details (comment added).
//   • Back to Feed link — Returns to the original feed → Social Feed / Group
//     Feed.

/// The screen of one post with its comments.
struct PostDetailsView: View {
    let postID: String
    var startsWithReport: Bool = false

    @Environment(SocialStore.self) private var social
    @Environment(CommunityStore.self) private var community
    @Environment(ModerationStore.self) private var moderation
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @Environment(NotificationStore.self) private var notifications
    @State private var composer = CommentComposerViewModel()
    @State private var commentToDelete: PostComment? = nil
    @State private var reportTarget: ReportTarget? = nil
    @State private var banner: SocialBanner? = nil
    @State private var showDelete = false
    @State private var didOpenReport = false

    /// A post written with Create Post (SocialStore) or a demo group post (CommunityStore).
    private var post: Post? {
        social.post(id: postID) ?? community.groupPosts.first { $0.id == postID }
    }

    private var ownedBySocial: Bool { social.post(id: postID) != nil }

    var body: some View {
        Group {
            if let post {
                if moderation.isRemoved(post.id) {
                    unavailable(title: "Post removed",
                                message: "An admin removed this post because it broke the community guidelines.",
                                groupID: post.groupID)
                } else if community.hostRemovedPostIDs.contains(post.id) && post.authorID != SocialStore.meID {
                    unavailable(title: "Post removed", message: "The group's host removed this post.", groupID: post.groupID)
                } else if blocks.isBlocked(post.authorID) {
                    unavailable(title: "Post hidden", message: "You blocked the person who wrote this. Unblock them to see their posts.",
                                groupID: post.groupID)
                } else {
                    content(post)
                }
            } else {
                unavailable(title: "Post not found", message: "It may have been deleted by its author.", groupID: nil)
            }
        }
        .wtBackPill(post?.groupID != nil ? "Group Feed" : "Social Feed")
        .onAppear {
            if startsWithReport && !didOpenReport, let post, post.authorID != SocialStore.meID {
                didOpenReport = true
                reportTarget = ReportTarget(kind: .post, contentID: post.id, reportedUserID: post.authorID, excerpt: post.text)
            }
        }
    }

    // MARK: Content

    /// The post, its buttons and its comments.
    private func content(_ post: Post) -> some View {
        let names = SocialNames(social: social, profile: profile)
        let comments = visibleComments(of: post)
        let isMine = post.authorID == SocialStore.meID

        return WTScreen(title: "Post") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if let banner {
                    InlineMessage(text: banner.text, kind: banner.kind)
                } else if let confirmation = composer.confirmation {
                    InlineMessage(text: confirmation, kind: .success)
                }

                if let groupID = post.groupID {
                    InfoPill(text: community.group(id: groupID)?.name ?? "Group post", systemImage: "person.3.fill",
                             tint: WTColor.blue)
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 12) {
                        PostAuthorRow(post: post)
                        Text(post.text)
                            .font(.body)
                            .foregroundStyle(WTColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                        if let url = post.imageURL { PostPhoto(url: url, authorName: names.name(post.authorID)) }
                        AttachedWorkoutCard(post: post)
                        if let badgeID = post.attachedBadgeID { AttachedBadgeRow(badgeID: badgeID) }
                        WTDivider()
                        PostActionBar(post: post,
                                      likeCount: likeCount(post),
                                      liked: isLiked(post),
                                      commentCount: comments.count,
                                      onLike: { toggleLike(post) },
                                      onReport: { openReport(for: post) },
                                      onComment: {})
                    }
                }

                SectionLabel("Comments")
                if comments.isEmpty {
                    EmptyStateView(systemImage: "bubble.left", title: "No comments yet",
                                   message: "Be the first to say something kind.")
                } else {
                    ForEach(comments) { comment in
                        commentRow(comment, on: post, names: names)
                    }
                }

                commentBox(post)

                if isMine && ownedBySocial {
                    SecondaryButton(title: "Edit Post", systemImage: "pencil") {
                        router.push(.social(.editPost(postID: post.id)))
                    }
                    DestructiveButton(title: "Delete Post", systemImage: "trash") {
                        withAnimation(.easeOut(duration: 0.15)) { showDelete = true }
                    }
                }
                if isMine && ownedBySocial && AppConfig.showDeveloperTools {
                    LinkButton(title: "Demo: simulate a like and a comment", systemImage: "wand.and.stars") { simulateActivity(on: post) }
                }
                LinkButton(title: "Back") { goBack() }
            }
        }
        .overlay {
            if let target = reportTarget {
                ReportDialog(target: target,
                             onDone: { outcome in
                                 reportTarget = nil
                                 switch outcome {
                                 case .sent:
                                     banner = SocialBanner(text: "Report sent. Thank you for keeping WellTogether safe.", kind: .success)
                                 case .duplicate:
                                     banner = SocialBanner(text: ReportViewModel.duplicateMessage, kind: .info)
                                 }
                             },
                             onCancel: { withAnimation(.easeOut(duration: 0.15)) { reportTarget = nil } })
            }
            if let comment = commentToDelete {
                WTConfirmDialog(title: "Delete your comment?", message: "This can't be undone.", confirmTitle: "Delete",
                                onConfirm: {
                                    if composer.editing?.id == comment.id { composer.cancelEdit() }
                                    social.deleteOwnComment(comment.id, on: post.id)
                                    commentToDelete = nil
                                },
                                onCancel: { commentToDelete = nil })
            }
            if showDelete {
                WTConfirmDialog(title: "Delete this post?",
                                message: "It will be removed from your friends' feeds. This can't be undone.",
                                confirmTitle: "Delete Post",
                                onConfirm: {
                                    showDelete = false
                                    social.deleteOwnPost(post.id)
                                    router.confirm("Post deleted")
                                    goBack()
                                },
                                onCancel: { withAnimation(.easeOut(duration: 0.15)) { showDelete = false } })
            }
        }
    }

    private func visibleComments(of post: Post) -> [PostComment] {
        social.comments(for: post).filter { !moderation.isRemoved($0.id) && !blocks.isBlocked($0.authorID) }
    }

    /// Demo only: there is one member on this device, so a friend's reaction has to be simulated.
    private func simulateActivity(on post: Post) {
        guard let friend = social.friends.first(where: { !blocks.isBlocked($0.id) }) else {
            banner = SocialBanner(text: "Add a friend first.", kind: .info)
            return
        }
        social.receiveLike(from: friend.id, on: post.id, blocks: blocks, notifications: notifications)
        social.receiveComment("Well done, keep going!", from: friend.id, on: post.id, blocks: blocks, notifications: notifications)
    }

    /// One comment, with buttons to edit, delete or report it.
    private func commentRow(_ comment: PostComment, on post: Post, names: SocialNames) -> some View {
        let isMine = comment.authorID == SocialStore.meID
        return WTCard(padding: 12) {
            HStack(alignment: .top, spacing: 10) {
                Button {
                    if isMine {
                        router.push(.shared(.myProfile))
                    } else {
                        router.push(.social(.publicProfile(userID: comment.authorID)))
                    }
                } label: {
                    PersonAvatar(member: names.member(comment.authorID), size: 36)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(names.name(comment.authorID)) profile")

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(isMine ? "\(names.name(comment.authorID)) (you)" : names.name(comment.authorID))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                        Text(comment.date.relativeText + (comment.editedAt == nil ? "" : " · edited")).font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                    Text(comment.text)
                        .font(.subheadline)
                        .foregroundStyle(WTColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isMine {
                    Menu {
                        Button("Edit", systemImage: "pencil") { composer.beginEdit(comment) }
                        Button("Delete", systemImage: "trash", role: .destructive) { commentToDelete = comment }
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundStyle(WTColor.textSecondary)
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Edit or delete your comment")
                } else {
                    Button {
                        reportTarget = ReportTarget(kind: .comment, contentID: comment.id,
                                                    reportedUserID: comment.authorID, excerpt: comment.text)
                    } label: {
                        Image(systemName: "flag")
                            .font(.footnote)
                            .foregroundStyle(WTColor.textMuted)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Report comment")
                }
            }
        }
    }

    /// The box for writing or editing a comment.
    private func commentBox(_ post: Post) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if composer.editing != nil {
                HStack {
                    Text("Editing your comment").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textSecondary)
                    Spacer(minLength: 8)
                    LinkButton(title: "Cancel") { composer.cancelEdit() }
                        .fixedSize()
                }
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("", text: $composer.text,
                          prompt: Text("Add a comment…").foregroundStyle(WTColor.textMuted), axis: .vertical)
                    .lineLimit(1...4)
                    .foregroundStyle(WTColor.textPrimary)
                    .padding(14)
                    .background(WTColor.surface1.opacity(0.7),
                                in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
                        .strokeBorder(composer.error == nil ? WTColor.border : WTColor.error, lineWidth: 1))
                    .accessibilityLabel("Add a comment")
                    .onChange(of: composer.text) { _, _ in
                        composer.textChanged()
                        banner = nil
                    }

                Button {
                    composer.send(to: post.id, social: social) {
                        visibleComments(of: self.post ?? post).count
                    }
                } label: {
                    Image(systemName: "paperplane.fill")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(composer.canSend ? WTColor.orangeText : WTColor.textMuted)
                        .frame(width: 48, height: 48)
                        .wtGlass(radius: WTRadius.control)
                }
                .buttonStyle(.plain)
                .disabled(!composer.canSend)
                .accessibilityLabel(composer.editing == nil ? "Send comment" : "Save comment")
            }
            HStack {
                if let error = composer.error {
                    Text(error).font(.footnote).foregroundStyle(WTColor.error)
                }
                Spacer(minLength: 8)
                Text(composer.counterText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(composer.characterCount > SocialStore.maxCommentLength ? WTColor.error : WTColor.textMuted)
            }
        }
    }

    // MARK: Unavailable

    /// Shown when the post is deleted or may not be seen.
    private func unavailable(title: String, message: String, groupID: String?) -> some View {
        WTScreen(title: "Post") {
            EmptyStateView(systemImage: "eye.slash", title: title, message: message)
            SecondaryButton(title: "Back") { goBack() }
        }
    }

    // MARK: Actions

    private func isLiked(_ post: Post) -> Bool {
        ownedBySocial ? post.likedByMe : community.isLiked(post)
    }

    private func likeCount(_ post: Post) -> Int {
        ownedBySocial ? post.likeCount : community.likeCount(post)
    }

    /// Friends' posts and group posts are kept in different stores.
    private func toggleLike(_ post: Post) {
        if ownedBySocial {
            social.toggleLike(post.id)
        } else {
            community.toggleLike(post)
        }
    }

    /// Opens the report form for the post.
    private func openReport(for post: Post) {
        guard post.authorID != SocialStore.meID else { return }   // never your own post
        banner = nil
        withAnimation(.easeOut(duration: 0.15)) {
            reportTarget = ReportTarget(kind: .post, contentID: post.id, reportedUserID: post.authorID, excerpt: post.text)
        }
    }

    /// Always the screen the member came from: a feed, a profile or the notifications.
    private func goBack() { router.pop() }
}
