import SwiftUI

// Friends List — Feature 7
// OWNER: Sayed Hadi
// Design: Figma "Friends List_Sayed_202401416".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 54):
//   Searchable accepted friendships with routes to people search and pending
//   requests.
//
// UI elements → what they do:
//   • Header / Back — Returns to the feed → Social Feed.
//   • Search friends field — Filters accepted friends locally.
//   • Friend rows — Open that friend's public profile → Public User Profile.
//   • Find People button — Searches members who are not yet friends → Search
//     Users.
//   • Friend Requests (2) button — Reviews, accepts, declines or cancels
//     requests → Friend Requests.
//   • Invite Friends to a Challenge button — Chooses or creates a challenge
//     before sending invites → Challenges Dashboard.
//   • Feature: Achievement Badges —

/// The screen with my friends.
struct FriendsListView: View {
    @Environment(SocialStore.self) private var social
    @Environment(ChallengeStore.self) private var challenges
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @State private var vm = FriendsListViewModel()
    @State private var friendToRemove: Member? = nil

    var body: some View {
        let friends = vm.filteredFriends(social.friends)
        let incoming = social.incomingRequests.filter { !blocks.isBlocked($0.memberID) }
        let outgoing = social.outgoingRequests

        WTScreen(title: "Friends", subtitle: "Both people agree, then you see each other's friends-only posts.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTSearchField(text: $vm.query, prompt: "Search friends")

                if !incoming.isEmpty || !outgoing.isEmpty {
                    SectionLabel("Pending requests")
                    ForEach(incoming) { request in
                        if let member = social.member(id: request.memberID) {
                            requestCard(member: member, subtitle: "Wants to be your friend") {
                                RowActionButton(title: "Accept", style: .filled) {
                                    withAnimation(.snappy) { social.accept(requestID: request.id) }
                                    env.refreshBadges()
                                }
                                RowActionButton(title: "Decline") {
                                    withAnimation(.snappy) { social.decline(requestID: request.id) }
                                }
                            }
                        }
                    }
                    ForEach(outgoing) { request in
                        if let member = social.member(id: request.memberID) {
                            requestCard(member: member, subtitle: "Request sent \(request.date.relativeText)") {
                                RowActionButton(title: "Pending", isEnabled: false) {}
                                RowActionButton(title: "Cancel Request") {
                                    withAnimation(.snappy) { social.cancelRequest(to: member.id) }
                                }
                            }
                        }
                    }
                }

                SectionLabel(social.friends.count == 1 ? "1 friend" : "\(social.friends.count) friends")
                if social.friends.isEmpty {
                    EmptyStateView(systemImage: "person.2", title: "No friends yet",
                                   message: "Find people you know and send them a request.")
                } else if friends.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass", title: "No matches",
                                   message: "No friend matches \u{201C}\(vm.query)\u{201D}.")
                } else {
                    ForEach(friends) { friend in
                        friendRow(friend)
                    }
                }

                NavRow(systemImage: "hand.raised.fill", tint: WTColor.textSecondary, title: "Blocked members",
                       subtitle: blocks.blockedIDs.isEmpty ? "No one is blocked" : "\(blocks.blockedIDs.count) blocked") {
                    router.push(.social(.blockedMembers))
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Invite Friends to a Challenge", systemImage: "trophy") {
                    router.push(.challenges(.dashboard))
                }
                HStack(spacing: 10) {
                    SecondaryButton(title: "Find People") { router.push(.shared(.searchUsers)) }
                    SecondaryButton(title: incoming.isEmpty ? "Requests" : "Requests (\(incoming.count))") {
                        router.push(.shared(.friendRequests))
                    }
                }
            }
        }
        .overlay {
            if let friend = friendToRemove {
                WTConfirmDialog(title: "Remove \(friend.displayName)?",
                                message: "You will stop seeing their friends-only posts. You can send a new request later.",
                                confirmTitle: "Remove Friend",
                                onConfirm: {
                                    friendToRemove = nil
                                    withAnimation(.snappy) { social.removeFriend(friend.id) }
                                    env.refreshBadges()
                                },
                                onCancel: { withAnimation(.easeOut(duration: 0.15)) { friendToRemove = nil } })
            }
        }
        .wtBackPill("Social Feed")
    }

    // MARK: Rows

    /// One friend. Pressing it opens the profile.
    private func friendRow(_ friend: Member) -> some View {
        WTCard(padding: 12) {
            HStack(spacing: 10) {
                Button {
                    router.push(.social(.publicProfile(userID: friend.id)))
                } label: {
                    HStack(spacing: 12) {
                        PersonAvatar(member: friend)
                        VStack(alignment: .leading, spacing: 0) {
                            Text(friend.displayName).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            Text(subtitle(for: friend)).font(.footnote).foregroundStyle(WTColor.textSecondary).lineLimit(1)
                        }
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityHint("Opens their public profile")

                CompactButton(title: "Remove", style: .destructive) {
                    withAnimation(.easeOut(duration: 0.15)) { friendToRemove = friend }
                }
                .frame(minHeight: 44)
                .accessibilityLabel("Remove \(friend.displayName)")
            }
        }
    }

    private func requestCard<Actions: View>(member: Member, subtitle: String,
                                            @ViewBuilder actions: @escaping () -> Actions) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                PersonIdentityRow(member: member) {
                    router.push(.social(.publicProfile(userID: member.id)))
                }
                Text(subtitle).font(.footnote).foregroundStyle(WTColor.textSecondary)
                HStack(spacing: 10) {
                    actions()
                }
            }
        }
    }

    /// "8 challenges together", or their bio when there are none yet.
    private func subtitle(for friend: Member) -> String {
        let shared = challenges.challenges.filter { challenge in
            challenge.totals[friend.id] != nil && challenge.totals[ChallengeStore.meID] != nil
        }.count
        if shared == 0 { return friend.bio }
        return shared == 1 ? "1 challenge together" : "\(shared) challenges together"
    }
}
