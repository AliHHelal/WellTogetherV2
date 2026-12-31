import SwiftUI

// Challenge Leaderboard — Feature 5 · OWNER: Hussain
// Design: Figma "Challenge Leaderboard" (16:1751) · design document page 43.
//
// SPEC (design document, page 43):
//   Transparent rankings based on cumulative totals, with the current member
//   identified.
//
// UI elements → what they do:
//   • Header / Back — Returns to the challenge → Challenge Details.
//   • Snapshot header — Shows the date, challenge day and participant count.
//   • Leaderboard rows — Show rank, name and total; selecting a name opens
//     that member → Public User Profile (own row → My Profile).
//   • Ranking rule note — Explains that the highest total ranks first and ties
//     share a rank.
//   • Back to Challenge button — Returns to the overview → Challenge Details.
//
// Only accepted participants are ranked (ChallengeStore.ranking). Pending invitations never appear here.

/// The leaderboard screen.
struct ChallengeLeaderboardView: View {
    let challengeID: String

    @Environment(ChallengeStore.self) private var store
    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router

    var body: some View {
        Group {
            if let challenge = store.challenge(id: challengeID) {
                let ranking = store.ranking(of: challengeID)
                WTScreen(title: "Leaderboard", subtitle: challenge.name) {
                    VStack(alignment: .leading, spacing: WTSpace.m) {
                        snapshotCard(challenge, count: ranking.count)

                        if ranking.isEmpty {
                            EmptyStateView(systemImage: "list.number", title: "No participants yet",
                                           message: "Friends appear here after they accept the invitation.")
                        } else {
                            WTCard(padding: 14) {
                                VStack(spacing: 0) {
                                    ForEach(Array(ranking.enumerated()), id: \.element.id) { index, entry in
                                        if index > 0 { WTDivider() }
                                        ParticipantRow(entry: entry, challenge: challenge,
                                                       name: ChallengeNames.display(entry.memberID, social: social),
                                                       onTap: { open(entry.memberID) })
                                    }
                                }
                            }
                        }

                        InlineMessage(text: "The highest total ranks first. Members with the same total share a rank. Only friends who accepted the invitation are ranked.",
                                      kind: .info)
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    WTBottomBar {
                        SecondaryButton(title: "Back to Challenge") { router.pop() }
                    }
                }
            } else {
                WTScreen(title: "Leaderboard") {
                    EmptyStateView(systemImage: "trophy", title: "Challenge not found")
                }
            }
        }
        .wtBackPill("Challenge Details")
    }

    /// Today's date, the day of the challenge and the number of participants.
    private func snapshotCard(_ challenge: Challenge, count: Int) -> some View {
        WTCard {
            HStack(spacing: 14) {
                IconTile(systemName: "calendar", tint: WTColor.blue)
                VStack(alignment: .leading, spacing: 2) {
                    SectionLabel("Snapshot")
                    Text(Date().shortDay).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                    Text("\(store.dayText(of: challenge)) · \(count) participant\(count == 1 ? "" : "s")").wtSecondaryText()
                }
                Spacer(minLength: 0)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// Opens the person's profile.
    private func open(_ memberID: String) {
        if memberID == ChallengeStore.meID {
            router.push(.shared(.myProfile))
        } else {
            router.push(.social(.publicProfile(userID: memberID)))
        }
    }
}
