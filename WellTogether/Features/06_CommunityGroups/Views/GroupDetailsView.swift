import SwiftUI

// Group Details — Feature 6 · OWNER: Sayed Hadi
// Design: Figma "Group Details" (16:2136) and "(private)" (16:2230) · design document page 46.
//
// SPEC (design document, page 46):
//   Pre-join information. About, privacy, guidelines and member count appear
//   before the join action.
//
// UI elements → what they do:
//   • Header / Back — Returns to discovery → Community Discovery.
//   • Group header — Shows the name, privacy, category and member count.
//   • About this group — Describes the purpose of the community.
//   • Community guidelines — Participation expectations to read before
//     joining.
//   • Members list link — Browses the public member list → Group Members.
//   • Join Group button — Joins a public group and opens its discussion →
//     Group Feed.
//   • Back to Discovery link — Leaves without joining → Community Discovery.
//
// States of this one screen: public (not joined) · private (limited view + request) ·
// request sent · joined / host.  After a join the badge rules are re-checked (env.refreshBadges()).

/// The screen about one group.
struct GroupDetailsView: View {
    let groupID: String

    @Environment(CommunityStore.self) private var community
    @Environment(NotificationStore.self) private var notifications
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @Environment(SocialStore.self) private var social
    @State private var viewModel = GroupDetailsViewModel()
    @State private var showDeleteConfirm = false

    var body: some View {
        Group {
            if let group = community.group(id: groupID) {
                content(group)
            } else {
                WTScreen(title: "Group Details") {
                    EmptyStateView(systemImage: "person.3", title: "Group not found")
                }
            }
        }
        .overlay { deleteDialog }
        .wtBackPill("Community Discovery")
    }

    /// The parts of the screen. A private group shows less to people outside it.
    @ViewBuilder
    private func content(_ group: CommunityGroup) -> some View {
        let membership = community.membership(of: group.id)
        let canSeeInside = !group.isPrivate || membership == .member || membership == .host

        WTScreen(title: "Group Details") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                GroupHeaderCard(group: group, membership: membership)

                if membership == .pending {
                    InlineMessage(text: "Request sent. The host will review it, and the discussion unlocks once you are approved.",
                                  kind: .info)
                }
                if membership == .host {
                    InlineMessage(text: "You are the host of this group. Hosts look after their own group's discussion. Platform-wide moderation stays with the admins.",
                                  kind: .info)
                }

                sectionCard("About this group") {
                    Text(group.about).font(.body).foregroundStyle(WTColor.textPrimary)
                }

                sectionCard("Community guidelines") {
                    Text(group.guidelines).font(.body).foregroundStyle(WTColor.textPrimary)
                }
                NavRow(systemImage: "person.2.fill", tint: WTColor.blue, title: "Members",
                       subtitle: membersSubtitle(group)) {
                    router.push(.community(.groupMembers(groupID: group.id)))
                }
                if !canSeeInside {
                    LockedContentCard(title: "Discussion is locked",
                                      message: "The feed stays locked until the host approves your request.")
                }

                if membership == .pending && AppConfig.showDeveloperTools {
                    LinkButton(title: "Demo: simulate host approval", systemImage: "wand.and.stars") {
                        viewModel.simulateApproval(of: group, into: community, notifications: notifications, env: env)
                    }
                }

                if membership == .host {
                    SectionLabel("Manage group")
                    NavRow(systemImage: "pencil", tint: WTColor.orange, title: "Edit group",
                           subtitle: "Name, description, privacy, guidelines") {
                        router.push(.community(.editGroup(groupID: group.id)))
                    }
                    DestructiveButton(title: "Delete Group", systemImage: "trash") { showDeleteConfirm = true }
                }

                LinkButton(title: "Back to Discovery") { router.popTo(.community(.discovery)) }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar(group, membership: membership) }
    }

    /// Tells the host how many people are waiting.
    private func membersSubtitle(_ group: CommunityGroup) -> String {
        let waiting = community.joinRequests(for: group.id).count
        if waiting > 0 { return waiting == 1 ? "1 request to answer" : "\(waiting) requests to answer" }
        return "View public member list"
    }

    /// The question shown before the host deletes the group.
    @ViewBuilder
    private var deleteDialog: some View {
        if showDeleteConfirm, let group = community.group(id: groupID) {
            WTConfirmDialog(title: "Delete this group?",
                            message: "\(group.name), its member list and every post in it will be deleted for all \(group.memberCountText). This can't be undone.",
                            confirmTitle: "Delete Group",
                            onConfirm: {
                                showDeleteConfirm = false
                                router.popTo(.community(.discovery))
                                community.deleteGroup(group.id)
                                social.deletePosts(inGroup: group.id)
                                router.confirm("Group deleted")
                                env.refreshBadges()
                            },
                            onCancel: { showDeleteConfirm = false })
        }
    }

    /// The button that fits my place in the group.
    @ViewBuilder
    private func bottomBar(_ group: CommunityGroup, membership: GroupMembership) -> some View {
        WTBottomBar {
            switch membership {
            case .none:
                PrimaryButton(title: group.isPrivate ? "Request to Join" : "Join Group",
                              systemImage: group.isPrivate ? "lock.open.fill" : "person.badge.plus") {
                    if viewModel.join(group, into: community, notifications: notifications, env: env) == .joined {
                        router.confirm("You joined \(group.name)")
                        router.push(.community(.groupFeed(groupID: group.id)))
                    } else {
                        router.confirm("Request sent to the host")
                    }
                }
            case .pending:
                SecondaryButton(title: "Cancel Request") {
                    community.cancelRequest(group.id)
                    router.confirm("Request cancelled")
                }
            case .member, .host:
                PrimaryButton(title: "Open Group Feed", systemImage: "text.bubble.fill") {
                    router.push(.community(.groupFeed(groupID: group.id)))
                }
            }
        }
    }

    /// A card with a title.
    private func sectionCard<Body: View>(_ title: String, @ViewBuilder body: @escaping () -> Body) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 8) {
                SectionLabel(title)
                body()
            }
        }
    }
}
