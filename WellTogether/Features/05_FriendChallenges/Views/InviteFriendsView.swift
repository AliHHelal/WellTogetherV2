import SwiftUI

// Invite Friends — Feature 5 · OWNER: Hussain
// Design: Figma "Invite Friends" (16:1478) · design document page 41.
//
// SPEC (design document, page 41):
//   A friend picker for the challenge draft. Invited friends must accept
//   before they appear as participants.
//
// UI elements → what they do:
//   • Header / Back — Returns to the draft → Create Challenge.
//   • Draft summary — Shows the challenge name, target, dates and host.
//   • Search friends field — Filters existing friends by display name.
//   • Friend rows with checkboxes — Toggle invitation recipients in place.
//   • Selected count — Explains that friends must accept to join.
//   • Create & Send Invites button — Publishes the challenge and sends invitations →
//     Challenge Details.
//   • Cancel button — Discards the draft and unsent invitations →
//     Challenges Dashboard.
//
// Two modes: `challengeID == nil` → the draft from Create Challenge;
// otherwise "Invite More Friends" for a challenge that already exists.
// MVVM: selection + search live in InviteFriendsViewModel; only accepted friends (SocialStore.friends) are listed.

/// The screen for inviting friends.
struct InviteFriendsView: View {
    let challengeID: String?

    @Environment(ChallengeStore.self) private var store
    @Environment(SocialStore.self) private var social
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @State private var viewModel = InviteFriendsViewModel()

    private var existing: Challenge? { challengeID.flatMap { store.challenge(id: $0) } }
    private var isDraftMode: Bool { challengeID == nil }

    var body: some View {
        @Bindable var vm = viewModel

        WTScreen(title: isDraftMode ? "Invite Friends" : "Invite More Friends") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                summaryCard

                if social.friends.isEmpty {
                    EmptyStateView(systemImage: "person.2",
                                   title: "No friends yet",
                                   message: "Add friends first. Only accepted friends can be invited to a challenge.")
                    SecondaryButton(title: "Find Friends", systemImage: "magnifyingglass") {
                        router.push(.shared(.searchUsers))
                    }
                } else {
                    WTSearchField(text: $vm.search, prompt: "Search friends")

                    let candidates = vm.candidates(social: social, challenge: existing)
                    if candidates.isEmpty {
                        EmptyStateView(systemImage: "person.crop.circle.badge.questionmark",
                                       title: vm.search.isEmpty ? "Everyone is already invited" : "No friends match “\(vm.search)”")
                    } else {
                        WTCard(padding: 14) {
                            VStack(spacing: 0) {
                                ForEach(Array(candidates.enumerated()), id: \.element.id) { index, friend in
                                    if index > 0 { WTDivider() }
                                    CheckRow(title: friend.displayName, isChecked: vm.selected.contains(friend.id)) {
                                        vm.toggle(friend.id)
                                    }
                                }
                            }
                        }
                    }

                    let already = vm.alreadyInvited(social: social, challenge: existing)
                    if !already.isEmpty {
                        SectionLabel("Already in this challenge").padding(.top, WTSpace.xs)
                        WTCard(padding: 14) {
                            VStack(spacing: 0) {
                                ForEach(already) { friend in
                                    PendingInviteeRow(memberID: friend.id, name: friend.displayName,
                                                      label: existing?.totals[friend.id] != nil ? "Joined" : "Invited")
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(vm.countText).font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                        Text("Friends must accept before they join. They only appear on the leaderboard after they accept.")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if isDraftMode {
                    PrimaryButton(title: "Create & Send Invites", systemImage: "paperplane.fill", isEnabled: store.draft != nil) {
                        if let challenge = vm.createAndSend(into: store, notifications: notifications) {
                            // Dashboard → Details, without the form screens in the back stack.
                            router.popTo(.challenges(.dashboard))
                            router.push(.challenges(.details(challengeID: challenge.id)))
                            router.confirm(challenge.pendingInviteeIDs.isEmpty ? "Challenge created" : "Challenge created, invitations sent")
                        }
                    }
                    LinkButton(title: "Cancel") {
                        store.draft = nil
                        router.popTo(.challenges(.dashboard))
                    }
                } else {
                    PrimaryButton(title: "Send Invites", systemImage: "paperplane.fill", isEnabled: !vm.selected.isEmpty) {
                        if let challengeID {
                            vm.sendMore(to: challengeID, into: store)
                            router.confirm("Invitations sent")
                            router.pop()
                        }
                    }
                    LinkButton(title: "Cancel") { router.pop() }
                }
            }
        }
        .wtBackPill(isDraftMode ? "Create Challenge" : "Challenge Details")
    }

    // MARK: Draft summary

    /// A last look at the new challenge before it is created.
    @ViewBuilder
    private var summaryCard: some View {
        if let draft = store.draft, isDraftMode {
            WTCard {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Your challenge")
                    Text(draft.name).wtHeading()
                    summaryLine("Type", draft.type.rawValue)
                    summaryLine("Target", "\(Format.number(draft.targetPerParticipant, decimals: 1)) \(draft.type.unit) each")
                    summaryLine("Dates", "\(draft.startDate.dayMonth) – \(draft.endDate.dayMonth)")
                    summaryLine("Host", "You")
                }
            }
        } else if let existing {
            WTCard {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel("Challenge")
                    Text(existing.name).wtHeading()
                    summaryLine("Target", "\(existing.targetText) each")
                    summaryLine("Dates", existing.dateRangeText)
                    summaryLine("Host", store.host(of: existing) == "You" ? "You" : social.name(of: existing.hostID))
                }
            }
        } else if isDraftMode {
            InlineMessage(text: "There is no draft to send. Go back and fill in the challenge form.", kind: .warning)
        } else {
            EmptyStateView(systemImage: "trophy", title: "Challenge not found")
        }
    }

    /// One line with a label and a value.
    private func summaryLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).foregroundStyle(WTColor.textSecondary)
            Spacer(minLength: 12)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}
