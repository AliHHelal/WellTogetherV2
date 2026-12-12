import SwiftUI

// Group Members — Feature 6 · OWNER: Hussain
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

struct GroupMembersView: View {
    let groupID: String

    @Environment(CommunityStore.self) private var community
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(Router.self) private var router
    @State private var viewModel = GroupMembersViewModel()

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
        .wtBackPill("Group Feed")
    }

    @ViewBuilder
    private func content(_ group: CommunityGroup) -> some View {
        @Bindable var vm = viewModel
        let membership = community.membership(of: group.id)
        let isInside = membership == .member || membership == .host
        let rows = vm.rows(for: group, social: social, myName: profile.profile.displayName)

        WTScreen(title: "Members") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                GroupHeaderCard(group: group, membership: membership)

                WTSearchField(text: $vm.search, prompt: "Search members")

                if rows.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass", title: "No members found",
                                   message: "Try a different name.")
                } else {
                    WTCard(padding: 14) {
                        VStack(spacing: 0) {
                            ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                                if index > 0 { WTDivider() }
                                memberRow(row)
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
