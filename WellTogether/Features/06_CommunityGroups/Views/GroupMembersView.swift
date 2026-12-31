import SwiftUI

// Group Members — Feature 6 · OWNER: Sayed Hadi
// Design: Figma "Group Members" (16:2673) · design document page 49.
//
// SPEC (design document, page 49):
//   The member list of a group. Host and member labels make authority clear.
//
// UI elements → what they do:
//   • Header / Back — Returns to the feed → Group Feed.
//   • Group header — Shows the name, member count and privacy.
//   • Search members field — Filters the member list in place.
//   • Member rows — Show name and role label (Host or member); opening one →
//     Public User Profile (own row → My Profile).
//   • Return to Discussion — Returns to the feed → Group Feed.
//
// Names come from SocialStore.directory. Members of a private group are hidden from people who have not joined.
// MVVM: the search filter and the row list are built by GroupMembersViewModel.

/// The screen with the group's members.
struct GroupMembersView: View {
    let groupID: String

    @Environment(CommunityStore.self) private var community
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(BlockStore.self) private var blocks
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @State private var viewModel = GroupMembersViewModel()
    @State private var memberToRemove: GroupMemberRow?

    var body: some View {
        Group {
            if let group = community.group(id: groupID) {
                content(group)
            } else {
                WTScreen(title: "Group Members") {
                    EmptyStateView(systemImage: "person.3", title: "Group not found")
                }
            }
        }
        .overlay { removeDialog }
        .wtBackPill("Group Feed")
    }

    /// The search, the requests and the member list.
    @ViewBuilder
    private func content(_ group: CommunityGroup) -> some View {
        @Bindable var vm = viewModel
        let membership = community.membership(of: group.id)
        let isInside = membership == .member || membership == .host
        let rows = vm.rows(for: group, social: social, myName: profile.profile.displayName)
            .filter { membership == .host || !blocks.isBlocked($0.id) }   // a host still manages everyone

        WTScreen(title: "Members") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                GroupHeaderCard(group: group, membership: membership)

                if membership == .host && group.isPrivate { requests(group) }

                WTSearchField(text: $vm.search, prompt: "Search members")

                if rows.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass", title: "No members found",
                                   message: "Try a different name.")
                } else {
                    WTCard(padding: 14) {
                        VStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                if index > 0 { WTDivider() }
                                HStack(spacing: 4) {
                                    memberRow(row)
                                    if membership == .host && !row.isHost {
                                        Button { memberToRemove = row } label: {
                                            Image(systemName: "person.badge.minus")
                                                .foregroundStyle(WTColor.error)
                                                .frame(width: 44, height: 44)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityLabel("Remove \(row.name) from the group")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if isInside {
                    PrimaryButton(title: "Return to Discussion", systemImage: "text.bubble.fill") {
                        router.popTo(.community(.groupFeed(groupID: group.id)))
                    }
                } else {
                    SecondaryButton(title: "Back to Group Details") {
                        router.popTo(.community(.groupDetails(groupID: group.id)))
                    }
                }
            }
        }
    }

    // MARK: Host tools

    /// People waiting to join. Shown to the host only.
    @ViewBuilder
    private func requests(_ group: CommunityGroup) -> some View {
        let waiting = community.joinRequests(for: group.id).filter { !blocks.isBlocked($0.memberID) }
        SectionLabel("Requests to join")
        if waiting.isEmpty {
            Text("No one is waiting.").wtSecondaryText()
        }
        ForEach(waiting) { request in
            WTCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        GroupPersonAvatar(id: request.memberID, name: social.name(of: request.memberID))
                        VStack(alignment: .leading, spacing: 0) {
                            Text(social.name(of: request.memberID)).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                            Text("Asked \(request.date.relativeText)").wtSecondaryText()
                        }
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 10) {
                        RowActionButton(title: "Approve", style: .filled) {
                            withAnimation(.snappy) { community.answer(request, approve: true) }
                        }
                        RowActionButton(title: "Decline") {
                            withAnimation(.snappy) { community.answer(request, approve: false) }
                        }
                    }
                }
            }
        }
        if AppConfig.showDeveloperTools {
            LinkButton(title: "Demo: simulate a join request", systemImage: "wand.and.stars") { simulateRequest(group) }
        }
    }

    /// Demo only: there is one member on this device, so another person's request has to be simulated.
    private func simulateRequest(_ group: CommunityGroup) {
        guard let person = social.directory.first(where: { member in
            !blocks.isBlocked(member.id) && !group.memberIDs.contains(member.id)
                && !community.joinRequests(for: group.id).contains { $0.memberID == member.id }
        }), community.receiveJoinRequest(from: person.id, to: group.id) else { return }
        notifications.add(AppNotification(kind: .groupActivity,
                                          title: "\(person.displayName) wants to join \(group.name)",
                                          body: "Open the member list to approve or decline.",
                                          targetID: group.id))
    }

    /// The question shown before a member is removed.
    @ViewBuilder
    private var removeDialog: some View {
        if let row = memberToRemove {
            WTConfirmDialog(title: "Remove \(row.name)?",
                            message: "They will leave the group and stop seeing its discussion. Their earlier posts stay unless you remove them.",
                            confirmTitle: "Remove",
                            onConfirm: {
                                community.removeMember(row.id, from: groupID)
                                memberToRemove = nil
                            },
                            onCancel: { memberToRemove = nil })
        }
    }

    /// One member. Pressing it opens the profile.
    private func memberRow(_ row: GroupMemberRow) -> some View {
        Button {
            if row.isMe {
                router.push(.shared(.myProfile))
            } else {
                router.push(.social(.publicProfile(userID: row.id)))
            }
        } label: {
            HStack(spacing: 12) {
                GroupPersonAvatar(id: row.id, name: row.name)
                VStack(alignment: .leading, spacing: 0) {
                    Text(row.isMe ? "\(row.name) (you)" : row.name)
                        .font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    if !row.bio.isEmpty {
                        Text(row.bio).font(.footnote).foregroundStyle(WTColor.textSecondary).lineLimit(1)
                    }
                }
                Spacer(minLength: 8)
                StatusPill(text: row.roleLabel, tint: row.isHost ? WTColor.limeText : WTColor.textSecondary)
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens their profile")
    }
}
