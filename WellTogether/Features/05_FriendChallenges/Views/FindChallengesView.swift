import SwiftUI

// Find Challenges — Friend Challenges (Sprint 4)
// OWNER: Hussain Ibrahim
// Running challenges the member can join: open to everyone, or shared by a friend.

/// The screen for finding a challenge to join.
struct FindChallengesView: View {
    @Environment(ChallengeStore.self) private var store
    @Environment(SocialStore.self) private var social
    @Environment(BlockStore.self) private var blocks
    @Environment(Router.self) private var router
    @State private var search = ""

    /// Challenges I can join that match the search. Blocked hosts are left out.
    private var results: [Challenge] {
        let query = search.trimmingCharacters(in: .whitespaces)
        return store.joinableChallenges(friendIDs: Set(social.friends.map(\.id))).filter { challenge in
            !blocks.isBlocked(challenge.hostID)
                && (query.isEmpty || challenge.name.localizedCaseInsensitiveContains(query)
                    || challenge.typeName.localizedCaseInsensitiveContains(query))
        }
    }

    var body: some View {
        WTScreen(title: "Find Challenges", subtitle: "Everyone starts from 0 when they join.") {
            WTSearchField(text: $search, prompt: "Search by name or type")
            if results.isEmpty {
                EmptyStateView(systemImage: "magnifyingglass",
                               title: search.isEmpty ? "Nothing to join right now" : "No matches",
                               message: search.isEmpty ? "Create a challenge and set it to Open so others can join."
                                                       : "Try a different name or type.")
            }
            ForEach(results) { challenge in
                NavRow(systemImage: challenge.symbol, tint: WTColor.orange, title: challenge.name,
                       subtitle: "\(challenge.targetText) each · \(store.dayText(of: challenge)) · by \(social.name(of: challenge.hostID))") {
                    router.push(.challenges(.details(challengeID: challenge.id)))
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Create Challenge", systemImage: "plus") { router.push(.challenges(.create)) }
            }
        }
        .wtBackPill("Challenges")
    }
}
