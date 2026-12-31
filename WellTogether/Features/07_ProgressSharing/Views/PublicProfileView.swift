import SwiftUI

// Public User Profile — Feature 7
// OWNER: Sayed Hadi
// Design: Figma "Public User Profile" and "Public User Profile (report sent)".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 53):
//   Another member's public profile. Only public achievements and posts are
//   shown; private workout logs, meal diaries and check-ins are never exposed.
//
// UI elements → what they do:
//   • Header / Back — Returns to the screen that opened it → Social Feed /
//     Challenge Leaderboard / Group Members / Friends List / Search Users.
//   • Avatar — An image placeholder only.
//   • Name and bio — Shows the display name, short biography and public post
//     count.
//   • Connection status button — Follow toggles in place; Add Friend sends a
//     request (pending state); unfriending needs confirmation.
//   • View Shared Posts button — Opens the feed filtered to this member →
//     Social Feed (filtered).
//   • Public achievement — Inspects a public badge without exposing private
//     goal data → Badge Details.
//   • Report User button — Opens a reason dialog in place; Submit → report-
//     sent state, Cancel → profile.

/// The screen about another member.
struct PublicProfileView: View {
    let userID: String

    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(ModerationStore.self) private var moderation
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @State private var showBlock = false
    @State private var reportTarget: ReportTarget? = nil
    @State private var banner: SocialBanner? = nil
    @State private var showRemoveFriend = false

    private var isMe: Bool { userID == SocialStore.meID }

    var body: some View {
        Group {
            if blocks.isBlocked(userID) {
                blockedState
            } else if isMe || social.member(id: userID) != nil {
                content
            } else {
                WTScreen(title: "Profile") {
                    EmptyStateView(systemImage: "person.crop.circle.badge.questionmark", title: "Profile not found",
                                   message: "This member may have left WellTogether.")
                }
            }
        }
        .wtBackPill("Back")
    }

    /// Shown when I blocked this person.
    private var blockedState: some View {
        WTScreen(title: "Profile") {
            EmptyStateView(systemImage: "hand.raised.fill", title: "You blocked \(social.name(of: userID))",
                           message: "You don't see their posts, comments or requests. They are not told.")
            SecondaryButton(title: "Unblock", systemImage: "hand.raised.slash") { blocks.unblock(userID) }
        }
    }

    // MARK: Content

    /// The profile, the badges and the public posts.
    private var content: some View {
        let names = SocialNames(social: social, profile: profile)
        let member = names.member(userID)
        let posts = isMe ? social.feed(filterAuthorID: userID, isHidden: moderation.isRemoved).filter { $0.audience == .publicPost }
                         : social.publicPosts(of: userID, isHidden: moderation.isRemoved)
        let badges = social.publicBadgeIDs(of: userID).compactMap { id in BadgeCatalog.all.first { $0.id == id } }

        return WTScreen(title: "Profile") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                VStack(spacing: 10) {
                    PersonAvatar(member: member, size: 84)
                    Text(member.displayName).wtHeading()
                    Text(isMe ? profile.profile.handle : social.handle(of: userID))
                        .font(.subheadline).foregroundStyle(WTColor.textSecondary)
                    if !member.bio.isEmpty {
                        Text(member.bio)
                            .wtSecondaryText()
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        StatusPill(text: posts.count == 1 ? "1 public post" : "\(posts.count) public posts")
                        StatusPill(text: badges.count == 1 ? "1 badge" : "\(badges.count) badges", tint: WTColor.limeText)
                    }
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)

                if let banner {
                    InlineMessage(text: banner.text, kind: banner.kind)
                }

                if !isMe {
                    connectionButtons
                }

                SecondaryButton(title: "View Shared Posts", systemImage: "text.bubble") {
                    router.push(.social(.feed(filterAuthorID: userID)))
                }

                SectionLabel("Public achievements")
                if badges.isEmpty {
                    Text("No public achievements yet.").wtSecondaryText()
                } else {
                    ForEach(badges) { badge in
                        NavRow(systemImage: badge.symbol, tint: WTColor.lime, title: badge.title,
                               subtitle: "Public achievement") {
                            router.push(.achievements(.badgeDetails(badgeID: badge.id)))
                        }
                    }
                }

                SectionLabel("Public posts")
                if posts.isEmpty {
                    EmptyStateView(systemImage: "text.bubble", title: "No public posts yet")
                } else {
                    ForEach(posts) { post in
                        PostCard(post: post)
                    }
                }

                Label("Workout logs, meal diaries and wellness check-ins are private and never shown here.",
                      systemImage: "lock.fill")
                    .font(.footnote)
                    .foregroundStyle(WTColor.textSecondary)

                if !isMe {
                    DestructiveButton(title: "Block \(member.displayName)", systemImage: "hand.raised") { showBlock = true }
                }
                if !isMe && banner?.kind != .success {
                    DestructiveButton(title: "Report User", systemImage: "flag") {
                        banner = nil
                        withAnimation(.easeOut(duration: 0.15)) {
                            reportTarget = ReportTarget(kind: .profile, contentID: nil, reportedUserID: userID,
                                                        excerpt: member.bio.isEmpty ? member.displayName : member.bio)
                        }
                    }
                }
            }
        }
        .overlay {
            if let target = reportTarget {
                ReportDialog(target: target,
                             onDone: { outcome in
                                 reportTarget = nil
                                 switch outcome {
                                 case .sent: banner = SocialBanner(text: "Report sent. Our team will review it.", kind: .success)
                                 case .duplicate: banner = SocialBanner(text: ReportViewModel.duplicateMessage, kind: .info)
                                 }
                             },
                             onCancel: { withAnimation(.easeOut(duration: 0.15)) { reportTarget = nil } })
            }
            if showBlock {
                WTConfirmDialog(title: "Block \(member.displayName)?",
                                message: "You stop being friends and no longer see their posts, comments or requests. They are not told. You can unblock them from Friends.",
                                confirmTitle: "Block",
                                onConfirm: {
                                    showBlock = false
                                    social.block(userID, in: blocks)
                                    env.refreshBadges()
                                },
                                onCancel: { showBlock = false })
            }
            if showRemoveFriend {
                WTConfirmDialog(title: "Remove \(member.displayName)?",
                                message: "You will stop seeing their friends-only posts. You can send a new request later.",
                                confirmTitle: "Remove Friend",
                                onConfirm: {
                                    showRemoveFriend = false
                                    social.removeFriend(userID)
                                    env.refreshBadges()
                                },
                                onCancel: { withAnimation(.easeOut(duration: 0.15)) { showRemoveFriend = false } })
            }
        }
    }

    /// Add / Requested / Accept / Remove — one clear action for the current friendship state.
    @ViewBuilder
    private var connectionButtons: some View {
        switch social.status(for: userID) {
        case .none:
            PrimaryButton(title: "Add Friend", systemImage: "person.badge.plus") {
                social.sendRequest(to: userID)
            }
        case .requestSent:
            HStack(spacing: 10) {
                RowActionButton(title: "Requested", isEnabled: false) {}
                    .accessibilityLabel("Friend request pending")
                RowActionButton(title: "Cancel Request") { social.cancelRequest(to: userID) }
            }
        case .requestReceived:
            HStack(spacing: 10) {
                RowActionButton(title: "Accept", style: .filled) {
                    if let request = social.incomingRequest(from: userID) {
                        social.accept(requestID: request.id)
                        env.refreshBadges()
                    }
                }
                RowActionButton(title: "Decline") {
                    if let request = social.incomingRequest(from: userID) {
                        social.decline(requestID: request.id)
                    }
                }
            }
        case .friends:
            HStack(spacing: 10) {
                RowActionButton(title: "Friends ✓", isEnabled: false) {}
                    .accessibilityLabel("You are friends")
                RowActionButton(title: "Remove Friend") {
                    withAnimation(.easeOut(duration: 0.15)) { showRemoveFriend = true }
                }
            }
        }
    }
}
