import SwiftUI

// Community Discovery — Feature 6 · OWNER: Sayed Hadi
// Design: Figma "Community Discovery" (16:2047) · design document page 45.
//
// SPEC (design document, page 45):
//   Search and category filters help members find a relevant community. Public
//   and private groups are labelled before joining.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Search communities field — Filters groups by name or description.
//   • Category filter — Filters by interest category.
//   • Group cards (public) — Show the group and open its information → Group
//     Details.
//   • Private group card — Shows the public description and a membership
//     request; the feed stays locked until approved → Group Details (private
//     group).
//   • Create Group button — Sets up a member-led community → Create Group.
//
// MVVM: search + category filtering live in CommunityDiscoveryViewModel; data in CommunityStore.

/// The screen for finding groups.
struct CommunityDiscoveryView: View {
    @Environment(CommunityStore.self) private var community
    @Environment(Router.self) private var router
    @State private var viewModel = CommunityDiscoveryViewModel()

    var body: some View {
        @Bindable var vm = viewModel
        let results = vm.filtered(community.groups)

        WTScreen(title: "Community", subtitle: "Find a group that fits your interests.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTSearchField(text: $vm.search, prompt: "Search communities")

                // Wraps onto a new line, so no category is cut off at the edge of the screen.
                FlowLayout(spacing: 8) {
                    ForEach([CommunityDiscoveryViewModel.allCategories] + community.categories, id: \.self) { category in
                        SelectableChip(title: category, isSelected: vm.category == category) {
                            vm.category = category
                        }
                    }
                }

                if results.isEmpty {
                    EmptyStateView(systemImage: "magnifyingglass",
                                   title: "No communities found",
                                   message: "Try a different search or category, or create your own group.")
                } else {
                    ForEach(results) { group in
                        GroupCard(group: group)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Create Group", systemImage: "plus") {
                    router.push(.community(.createGroup))
                }
            }
        }
        .wtBackPill("Home Dashboard")
    }
}

/// One group in the list.
private struct GroupCard: View {
    let group: CommunityGroup
    @Environment(CommunityStore.self) private var community
    @Environment(Router.self) private var router

    var body: some View {
        let membership = community.membership(of: group.id)

        Button {
            router.push(.community(.groupDetails(groupID: group.id)))
        } label: {
            WTCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        PictureTile(url: group.imageURL, systemName: "person.3.fill", tint: WTColor.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.name).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            Text("\(group.category) · \(group.memberCountText)").wtSecondaryText()
                        }
                        Spacer(minLength: 8)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
                    }
                    Text(group.about)
                        .font(.subheadline).foregroundStyle(WTColor.textSecondary)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    HStack(spacing: 8) {
                        PrivacyPill(group: group)
                        MembershipPill(membership: membership)
                        if group.isPrivate && membership == .none {
                            Text("Request to join").font(.footnote).foregroundStyle(WTColor.textSecondary)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the group information")
    }
}
