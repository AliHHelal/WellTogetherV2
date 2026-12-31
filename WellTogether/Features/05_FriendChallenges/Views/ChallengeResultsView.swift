import SwiftUI

// Challenge Results — Feature 5 · OWNER: Hussain
// Design: Figma "Challenge Results" (16:1851) · design document page 44.
//
// SPEC (design document, page 44):
//   The completed state of a challenge with final standings and the member's
//   result.
//
// UI elements → what they do:
//   • Header / Back — Returns to the challenge → Challenge Details.
//   • Completed header — Shows the name, final dates and "Completed" status.
//   • Final standings — Lists the final rank and total for each participant.
//   • Your final progress — Shows whether the target was met and the member's
//     rank.
//   • Participation result — Summarises how many participants reached the
//     target.
//   • Share Results button — Pre-fills a result post → Create Post.
//   • Back to Challenges button — Returns to the list with this challenge
//     under Completed → Challenges Dashboard.
//
// Shared with Feature 7: Share Results opens Create Post with `PostDraft(text:, challengeID:)`.

/// The screen of a finished challenge.
struct ChallengeResultsView: View {
    let challengeID: String

    @Environment(ChallengeStore.self) private var store
    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router

    var body: some View {
        Group {
            if let challenge = store.challenge(id: challengeID) {
                content(challenge)
            } else {
                WTScreen(title: "Challenge Results") {
                    EmptyStateView(systemImage: "trophy", title: "Challenge not found")
                }
            }
        }
        .wtBackPill("Challenge Details")
    }

    /// My result, the final places and the share button.
    @ViewBuilder
    private func content(_ challenge: Challenge) -> some View {
        let ranking = store.ranking(of: challenge.id)
        let myTotal = store.myTotal(in: challenge.id)
        let myRank = store.myRank(in: challenge.id)
        let reached = store.participantsWhoReachedTarget(challenge.id)
        let metTarget = myTotal >= challenge.targetPerParticipant

        WTScreen(title: "Challenge Results") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                // Completed header
                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            IconTile(systemName: "rosette", tint: WTColor.lime, size: 46)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(challenge.name).wtHeading()
                                Text("\(challenge.typeName) · \(challenge.dateRangeText)").wtSecondaryText()
                            }
                            Spacer(minLength: 8)
                        }
                        ChallengeStatusPill(status: .completed)
                    }
                }
                .accessibilityElement(children: .combine)

                // Your final progress
                if store.isParticipant(in: challenge.id) {
                    WTCard {
                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel("Your final progress")
                            HStack(alignment: .firstTextBaseline) {
                                Text(Format.number(myTotal, decimals: 1))
                                    .font(.system(size: 34, weight: .black)).fontWidth(.condensed)
                                    .foregroundStyle(WTColor.textPrimary)
                                Text("of \(challenge.targetText)").wtSecondaryText()
                                Spacer(minLength: 8)
                                if let myRank { StatusPill(text: "\(ChallengeStore.ordinal(myRank)) place", tint: WTColor.limeText) }
                            }
                            WTProgressBar(value: challenge.targetPerParticipant > 0 ? myTotal / challenge.targetPerParticipant : 0)
                            Label(metTarget ? "You reached the target" : "Target not reached this time",
                                  systemImage: metTarget ? "checkmark.circle.fill" : "flag.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(metTarget ? WTColor.success : WTColor.textSecondary)
                        }
                    }
                    .accessibilityElement(children: .combine)
                } else {
                    InlineMessage(text: "You were not a participant in this challenge.", kind: .info)
                }

                // Final standings
                SectionLabel("Final standings").padding(.top, WTSpace.xs)
                if ranking.isEmpty {
                    EmptyStateView(systemImage: "list.number", title: "No participants")
                } else {
                    WTCard(padding: 14) {
                        VStack(spacing: 0) {
                            ForEach(Array(ranking.enumerated()), id: \.element.id) { index, entry in
                                if index > 0 { WTDivider() }
                                ParticipantRow(entry: entry, challenge: challenge,
                                               name: ChallengeNames.display(entry.memberID, social: social),
                                               showTargetMet: true)
                            }
                        }
                    }
                }

                // Participation result
                WTCard {
                    HStack(spacing: 12) {
                        IconTile(systemName: "person.3.fill", tint: WTColor.blue)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(reached) of \(ranking.count) reached the target").font(.body.weight(.medium))
                                .foregroundStyle(WTColor.textPrimary)
                            Text("Target: \(challenge.targetText) each").wtSecondaryText()
                        }
                        Spacer(minLength: 0)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Share Results", systemImage: "square.and.arrow.up") {
                    let text = ChallengeResultsSummary.shareText(for: challenge, rank: myRank, total: myTotal)
                    router.push(.social(.createPost(draft: PostDraft(text: text, challengeID: challenge.id))))
                }
                SecondaryButton(title: "Back to Challenges") {
                    router.popTo(.challenges(.dashboard))
                }
            }
        }
    }
}
