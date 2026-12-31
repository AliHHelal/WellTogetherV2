import SwiftUI

// Search Users — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Search Users" (24:4574) and "(pending)" (24:4629) · design document page 79.
//
// Find public member identities and request friendship. Only public profile information is searchable.

/// The filters above the list.
private enum PeopleFilter: Hashable, CaseIterable {
    case all, notConnected, friends

    /// The text on the filter.
    var label: String {
        switch self {
        case .all: return "All"
        case .notConnected: return "Not connected"
        case .friends: return "Friends"
        }
    }
}

/// The screen for finding people.
struct SearchUsersView: View {
    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router
    @Environment(BlockStore.self) private var blocks
    @State private var query = ""
    @State private var filter: PeopleFilter = .all

    var body: some View {
        let people = results

        WTScreen(title: "Find People") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTSearchField(text: $query, prompt: "Search by name")

                FilterChips(options: PeopleFilter.allCases, selection: $filter) { $0.label }

                SectionLabel(query.trimmingCharacters(in: .whitespaces).isEmpty ? "Suggestions" : "Results")

                if people.isEmpty {
                    EmptyStateView(systemImage: "person.crop.circle.badge.questionmark",
                                   title: "No one found",
                                   message: "Try a different name, or clear the search to see suggestions.")
                }

                ForEach(people) { member in
                    PersonCard(member: member)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: waitingCount == 0 ? "Review Requests" : "Review Requests (\(waitingCount))") {
                    router.push(.shared(.friendRequests))
                }
                LinkButton(title: "Back to Friends") { router.popTo(.social(.friendsList)) }
            }
        }
        .wtBackPill("Friends List")
    }

    private var waitingCount: Int { social.incomingRequests.filter { !blocks.isBlocked($0.memberID) }.count }

    /// Public display name only; no private data is ever searched.
    private var results: [Member] {
        let text = query.trimmingCharacters(in: .whitespaces).lowercased()
        return social.directory
            .filter { !blocks.isBlocked($0.id) }
            .filter { !$0.isPrivate || social.status(for: $0.id) != .none }
            .filter { text.isEmpty || $0.displayName.lowercased().contains(text) }
            .filter { member in
                switch filter {
                case .all: return true
                case .notConnected: return social.status(for: member.id) != .friends
                case .friends: return social.status(for: member.id) == .friends
                }
            }
            .sorted { lhs, rhs in
                // People you can still add come first.
                let l = social.status(for: lhs.id) == .none ? 0 : 1
                let r = social.status(for: rhs.id) == .none ? 0 : 1
                return l == r ? lhs.displayName < rhs.displayName : l < r
            }
    }
}

/// One person with the friend button.
private struct PersonCard: View {
    let member: Member
    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router

    var body: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                PersonIdentityRow(member: member) {
                    router.push(.social(.publicProfile(userID: member.id)))
                }

                switch social.status(for: member.id) {
                case .none:
                    RowActionButton(title: "Add as Friend") { social.sendRequest(to: member.id) }
                case .requestSent:
                    HStack(spacing: 10) {
                        RowActionButton(title: "Pending", isEnabled: false) {}
                        RowActionButton(title: "Cancel Request") { social.cancelRequest(to: member.id) }
                    }
                case .requestReceived:
                    RowActionButton(title: "Review Request") { router.push(.shared(.friendRequests)) }
                case .friends:
                    HStack(spacing: 6) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(WTColor.success)
                        Text("Friends").font(.subheadline.weight(.medium)).foregroundStyle(WTColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 36)
                }
            }
        }
    }
}
