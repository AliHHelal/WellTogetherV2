import SwiftUI

// Challenge Details — Feature 5 · OWNER: Hussain
// Design: Figma "Challenge Details" (16:1582) and "(invitation)" (16:1664) · design document page 42.
//
// SPEC (design document, page 42):
//   An active challenge snapshot showing the member's own progress and the
//   overall participant list.
//
// UI elements → what they do:
//   • Header / Back — Returns to the list → Challenges Dashboard.
//   • Challenge header — Shows the name, type, dates, day count and per-person
//     target.
//   • Your progress — Shows the member's total against the target and the
//     amount remaining.
//   • Participants list — Shows accepted participants; pending invitations do
//     not enter rankings.
//   • View Leaderboard button — Compares totals and rank → Challenge
//     Leaderboard.
//   • Invite More Friends — Reopens the picker for the existing challenge →
//     Invite Friends.
//   • View Results button (completed) — Opens the later completed state →
//     Challenge Results.
//
// One screen, three states: active · invitation (Accept / Decline) · completed.
// MVVM: progress entry + validation live in ChallengeDetailsViewModel; data and rules in ChallengeStore.

/// The screen of one challenge.
struct ChallengeDetailsView: View {
    let challengeID: String

    @Environment(ChallengeStore.self) private var store
    @Environment(SocialStore.self) private var social
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @Environment(AppEnvironment.self) private var env
    @State private var viewModel = ChallengeDetailsViewModel()
    @State private var confirmation: Confirmation?

    private enum Confirmation { case decline, endNow, leave, cancel }

    var body: some View {
        Group {
            if let challenge = store.challenge(id: challengeID) {
                content(challenge)
            } else {
                WTScreen(title: "Challenge") {
                    EmptyStateView(systemImage: "trophy", title: "Challenge not found",
                                   message: "It may have been declined, cancelled or removed.")
                }
            }
        }
        .wtBackPill("Challenges Dashboard")
    }

    // MARK: Content

    /// The parts of the screen. An invited person sees less than someone who takes part.
    @ViewBuilder
    private func content(_ challenge: Challenge) -> some View {
        let isParticipant = store.isParticipant(in: challenge.id)

        WTScreen(title: challenge.status == .invited ? "Challenge Invitation" : "Challenge Details") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                headerCard(challenge)

                if challenge.status == .invited {
                    InlineMessage(
                        text: "\(social.name(of: challenge.hostID)) invited you. Accept to join and appear on the leaderboard, or decline to remove the invitation.",
                        kind: .info)
                }

                if isParticipant {
                    progressCard(challenge)
                }

                participantsCard(challenge)

                if challenge.status == .active && challenge.hostID == ChallengeStore.meID {
                    SectionLabel("Host tools").padding(.top, WTSpace.xs)
                    SecondaryButton(title: "Edit Challenge", systemImage: "pencil") {
                        router.push(.challenges(.edit(challengeID: challenge.id)))
                    }
                    if store.dayNumber(of: challenge) > 0 {
                        LinkButton(title: "End Challenge Now", systemImage: "flag.checkered") { ask(.endNow) }
                    }
                    DestructiveButton(title: "Cancel Challenge", systemImage: "trash") { ask(.cancel) }
                } else if challenge.status == .active && isParticipant {
                    DestructiveButton(title: "Leave Challenge", systemImage: "rectangle.portrait.and.arrow.right") { ask(.leave) }
                }
            }
        }
        .safeAreaInset(edge: .bottom) { bottomBar(challenge) }
        .overlay { dialog(challenge) }
    }

    private func ask(_ new: Confirmation) {
        withAnimation(.easeOut(duration: 0.15)) { confirmation = new }
    }

    /// The name, type, target, dates and host.
    private func headerCard(_ challenge: Challenge) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 12) {
                    IconTile(systemName: challenge.symbol, size: 46)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(challenge.name).wtHeading()
                        Text(challenge.typeName).wtSecondaryText()
                    }
                    Spacer(minLength: 8)
                }
                HStack(spacing: 8) {
                    ChallengeStatusPill(status: challenge.status)
                    StatusPill(text: store.dayText(of: challenge), tint: WTColor.blue)
                }
                WTDivider()
                infoLine("Dates", challenge.dateRangeText)
                infoLine("Target per person", challenge.targetText)
                infoLine("Host", challenge.hostID == ChallengeStore.meID ? "You" : social.name(of: challenge.hostID))
                infoLine("Visibility", challenge.visibility.rawValue)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// One line with a label and a value.
    private func infoLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).foregroundStyle(WTColor.textSecondary)
            Spacer(minLength: 12)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: Your progress

    /// My progress and the field for adding more.
    private func progressCard(_ challenge: Challenge) -> some View {
        @Bindable var vm = viewModel
        let total = store.myTotal(in: challenge.id)
        let fraction = challenge.targetPerParticipant > 0 ? total / challenge.targetPerParticipant : 0

        return WTCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel("Your progress")
                HStack(alignment: .firstTextBaseline) {
                    Text(Format.number(total, decimals: 1))
                        .font(.system(size: 34, weight: .black)).fontWidth(.condensed)
                        .foregroundStyle(WTColor.textPrimary)
                    Text("of \(challenge.targetText)").wtSecondaryText()
                    Spacer(minLength: 8)
                    if let rank = store.myRank(in: challenge.id) {
                        StatusPill(text: "\(ChallengeStore.ordinal(rank)) place", tint: WTColor.limeText)
                    }
                }
                WTProgressBar(value: fraction)
                Text(ChallengeDetailsViewModel.remainingText(for: challenge, total: total))
                    .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textSecondary)

                if challenge.status == .active && store.dayNumber(of: challenge) > 0 {
                    WTDivider()
                    WTTextField(title: "Add progress (\(challenge.unit))", text: $vm.progressText, prompt: "2500",
                                keyboard: .decimalPad, error: vm.progressError)
                    RowActionButton(title: "Add Progress") {
                        if vm.addProgress(to: challenge, into: store, notifications: notifications) { router.confirm("Progress added") }
                    }
                }
            }
        }
        .onChange(of: viewModel.progressText) { _, _ in viewModel.clearError() }
    }

    // MARK: Participants

    /// Everyone in the challenge, in order of their place.
    private func participantsCard(_ challenge: Challenge) -> some View {
        let ranking = store.ranking(of: challenge.id)
        return VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Participants (\(ranking.count))")
            WTCard(padding: 14) {
                VStack(spacing: 0) {
                    ForEach(Array(ranking.enumerated()), id: \.element.id) { index, entry in
                        if index > 0 { WTDivider() }
                        ParticipantRow(entry: entry, challenge: challenge,
                                       name: ChallengeNames.display(entry.memberID, social: social),
                                       showRank: challenge.status != .invited)
                    }
                    ForEach(challenge.pendingInviteeIDs, id: \.self) { id in
                        WTDivider()
                        PendingInviteeRow(memberID: id, name: ChallengeNames.display(id, social: social))
                    }
                }
            }
            if !challenge.pendingInviteeIDs.isEmpty {
                Text("Invited friends join the rankings only after they accept.")
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
        }
    }

    // MARK: Bottom bar

    /// The buttons that fit the challenge's status.
    @ViewBuilder
    private func bottomBar(_ challenge: Challenge) -> some View {
        WTBottomBar {
            switch challenge.status {
            case .invited:
                PrimaryButton(title: "Accept Challenge", systemImage: "checkmark") {
                    store.accept(challenge.id, notifications: notifications)
                    router.confirm("You joined the challenge")
                }
                DestructiveButton(title: "Decline") {
                    withAnimation(.easeOut(duration: 0.15)) { confirmation = .decline }
                }
            case .active where store.isJoinable(challenge.id):
                PrimaryButton(title: "Join Challenge", systemImage: "plus") {
                    let joined = withAnimation(.snappy) { store.join(challenge.id, notifications: notifications) }
                    if joined { router.confirm("You joined the challenge") }
                }
                SecondaryButton(title: "View Leaderboard", systemImage: "list.number") {
                    router.push(.challenges(.leaderboard(challengeID: challenge.id)))
                }
            case .active:
                PrimaryButton(title: "View Leaderboard", systemImage: "list.number") {
                    router.push(.challenges(.leaderboard(challengeID: challenge.id)))
                }
                SecondaryButton(title: "Invite More Friends", systemImage: "person.badge.plus") {
                    router.push(.challenges(.inviteFriends(challengeID: challenge.id)))
                }
            case .completed:
                PrimaryButton(title: "View Results", systemImage: "rosette") {
                    router.push(.challenges(.results(challengeID: challenge.id)))
                }
                SecondaryButton(title: "View Leaderboard") {
                    router.push(.challenges(.leaderboard(challengeID: challenge.id)))
                }
            }
        }
    }

    // MARK: Confirmation

    /// The question shown before declining, ending, leaving or cancelling.
    @ViewBuilder
    private func dialog(_ challenge: Challenge) -> some View {
        switch confirmation {
        case .decline:
            WTConfirmDialog(
                title: "Decline invitation?",
                message: "\(challenge.name) will be removed from your list. \(social.name(of: challenge.hostID)) can invite you again later.",
                confirmTitle: "Decline Invitation",
                cancelTitle: "Keep Invitation",
                onConfirm: {
                    confirmation = nil
                    store.decline(challenge.id)
                    router.confirm("Invitation declined")
                    router.pop()
                },
                onCancel: { withAnimation(.easeOut(duration: 0.15)) { confirmation = nil } })
        case .endNow:
            WTConfirmDialog(
                title: "End challenge now?",
                message: "Final standings are locked using today's totals and \(challenge.name) moves to Completed.",
                confirmTitle: "End Challenge",
                cancelTitle: "Keep Going",
                onConfirm: {
                    confirmation = nil
                    store.finish(challenge.id, notifications: notifications)
                    env.refreshBadges()
                },
                onCancel: { withAnimation(.easeOut(duration: 0.15)) { confirmation = nil } })
        case .leave:
            WTConfirmDialog(
                title: "Leave this challenge?",
                message: "Your total of \(challenge.amountText(store.myTotal(in: challenge.id))) is removed from the leaderboard. If you join again you start from 0.",
                confirmTitle: "Leave Challenge",
                cancelTitle: "Stay",
                onConfirm: {
                    confirmation = nil
                    router.pop()
                    store.leave(challenge.id)
                    router.confirm("You left the challenge")
                },
                onCancel: { withAnimation(.easeOut(duration: 0.15)) { confirmation = nil } })
        case .cancel:
            WTConfirmDialog(
                title: "Cancel this challenge?",
                message: "\(challenge.name) is deleted for everyone and no results are kept. To keep the standings, use End Challenge Now.",
                confirmTitle: "Cancel Challenge",
                cancelTitle: "Keep Challenge",
                onConfirm: {
                    confirmation = nil
                    router.pop()
                    store.cancel(challenge.id)
                    router.confirm("Challenge cancelled")
                },
                onCancel: { withAnimation(.easeOut(duration: 0.15)) { confirmation = nil } })
        case nil:
            EmptyView()
        }
    }
}
