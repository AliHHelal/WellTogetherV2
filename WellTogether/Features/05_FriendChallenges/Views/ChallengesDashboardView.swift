import SwiftUI

// Challenges Dashboard — Feature 5 · OWNER: Hussain
// Design: Figma "Challenges Dashboard" (16:1275) · design document page 39.
//
// SPEC (design document, page 39):
//   Active, invited and completed friend challenges in one list.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Challenge view filter — Filters challenges; selecting an invite opens it
//     with Accept / Decline.
//   • Active challenge card (Day 4 of 7) — Shows the active challenge and
//     participant progress → Challenge Details.
//   • Invitation card — Inspect an invitation before accepting or
//     declining → Challenge Details (invitation).
//   • Create Challenge button — Sets up a new challenge → Create Challenge.
//   • Completed challenge card — Opens the final standings → Challenge
//     Results.
//
// Data: ChallengeStore (challenges, status, rankings). No form here, so no view model is needed.

/// The screen with all my challenges.
struct ChallengesDashboardView: View {
    enum Filter: String, CaseIterable, Hashable {
        case all = "All", active = "Active", invited = "Invited", completed = "Completed"
    }

    @Environment(ChallengeStore.self) private var store
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @Environment(AppEnvironment.self) private var env
    @Environment(BlockStore.self) private var blocks
    @State private var filter: Filter = .all

    var body: some View {
        WTScreen(title: "Challenges", subtitle: "Compete with friends or join an open challenge.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: Filter.allCases, selection: $filter) { $0.rawValue }

                NavRow(systemImage: "magnifyingglass", tint: WTColor.blue, title: "Find Challenges",
                       subtitle: "Open challenges and ones your friends share") {
                    router.push(.challenges(.discover))
                }

                if visibleCount == 0 {
                    EmptyStateView(systemImage: "trophy",
                                   title: emptyTitle,
                                   message: "Start one with your friends, or find one to join.")
                } else {
                    section("Invitations", challenges: invitations, show: filter == .all || filter == .invited)
                    section("Active", challenges: store.challenges(with: .active), show: filter == .all || filter == .active)
                    section("Completed", challenges: store.challenges(with: .completed), show: filter == .all || filter == .completed)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Create Challenge", systemImage: "plus") {
                    router.push(.challenges(.create))
                }
            }
        }
        .wtBackPill("Home Dashboard")
        .task {
            store.completeFinishedChallenges()
            store.announceInvitations(to: notifications, isBlocked: blocks.isBlocked)
            store.announceDeadlines(to: notifications)
            env.refreshBadges()
        }
    }

    // MARK: Pieces

    private var invitations: [Challenge] {
        store.challenges(with: .invited).filter { !blocks.isBlocked($0.hostID) }
    }

    /// How many challenges the chosen filter shows.
    private var visibleCount: Int {
        switch filter {
        case .all: return invitations.count + store.activeCount + store.challenges(with: .completed).count
        case .active: return store.activeCount
        case .invited: return invitations.count
        case .completed: return store.challenges(with: .completed).count
        }
    }

    /// The title shown when the list is empty.
    private var emptyTitle: String {
        switch filter {
        case .all: return "No challenges yet"
        case .active: return "No active challenges"
        case .invited: return "No invitations"
        case .completed: return "No completed challenges"
        }
    }

    /// One group of cards with a title. Hidden when it is empty.
    @ViewBuilder
    private func section(_ title: String, challenges: [Challenge], show: Bool) -> some View {
        if show && !challenges.isEmpty {
            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel(title).padding(.top, WTSpace.xs)
                ForEach(challenges) { challenge in
                    ChallengeCard(challenge: challenge)
                }
            }
        }
    }
}

// MARK: - One challenge card

/// One challenge in the list.
private struct ChallengeCard: View {
    let challenge: Challenge
    @Environment(ChallengeStore.self) private var store
    @Environment(SocialStore.self) private var social
    @Environment(Router.self) private var router

    var body: some View {
        Button {
            router.push(destination)
        } label: {
            WTCard {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        IconTile(systemName: challenge.symbol, tint: tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(challenge.name).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            Text("\(challenge.typeName) · \(store.dayText(of: challenge))").wtSecondaryText()
                        }
                        Spacer(minLength: 8)
                        ChallengeStatusPill(status: challenge.status)
                    }

                    switch challenge.status {
                    case .active:
                        let total = store.myTotal(in: challenge.id)
                        WTProgressBar(value: challenge.targetPerParticipant > 0 ? total / challenge.targetPerParticipant : 0)
                        HStack {
                            Text("\(Format.number(total)) of \(challenge.targetText)")
                                .font(.footnote).foregroundStyle(WTColor.textSecondary)
                            Spacer()
                            Text(participantText).font(.footnote).foregroundStyle(WTColor.textSecondary)
                        }
                    case .invited:
                        Text("\(social.name(of: challenge.hostID)) invited you · target \(challenge.targetText) each")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    case .completed:
                        HStack {
                            if let rank = store.myRank(in: challenge.id) {
                                Text("You finished \(ChallengeStore.ordinal(rank))")
                                    .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            }
                            Spacer()
                            Text(participantText).font(.footnote).foregroundStyle(WTColor.textSecondary)
                        }
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(challenge.status == .completed ? "Opens the final results" : "Opens the challenge")
    }

    /// "1 participant" or "3 participants".
    private var participantText: String {
        let count = challenge.totals.count
        return "\(count) participant\(count == 1 ? "" : "s")"
    }

    private var tint: Color {
        challenge.status == .completed ? WTColor.textSecondary : WTColor.orange
    }

    /// A finished challenge opens its results and the others open their details.
    private var destination: Route {
        challenge.status == .completed
            ? .challenges(.results(challengeID: challenge.id))
            : .challenges(.details(challengeID: challenge.id))
    }
}
