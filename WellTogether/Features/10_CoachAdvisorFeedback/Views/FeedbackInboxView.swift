import SwiftUI

// Member Feedback Inbox — Feature 10
// OWNER: Sayed Hadi
// Design: Figma "Member Feedback Inbox_Sayed_202401416".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 66):
//   The member's view of received guidance. Sender roles and subjects are
//   explicit; members cannot see staff dashboards or other members.
//
// UI elements → what they do:
//   • Header / Back — Returns to Home → Home Dashboard.
//   • Filter feedback — Filters received feedback in place.
//   • Unread message row — Opens the training message and marks it read →
//     Feedback Details.
//   • (coach) Advisor message row — Opens the advisor's guidance → Feedback
//     Details (advisor message).
//   • Your support team — Shows the scope of each assigned support role.
//   • Return Home button — Returns to the member dashboard → Home Dashboard.

/// The screen with the feedback a member received.
struct FeedbackInboxView: View {
    @Environment(FeedbackStore.self) private var feedback
    @Environment(Router.self) private var router
    @State private var filter: InboxFilter = .all

    var body: some View {
        let inbox = feedback.inbox(for: SocialStore.meID)
        let shown = filter.apply(inbox)

        WTScreen(title: "Coach Feedback",
                 subtitle: feedback.unreadCount == 0 ? "All caught up" : "\(feedback.unreadCount) unread") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: InboxFilter.allCases, selection: $filter) { $0.rawValue }

                if inbox.isEmpty {
                    EmptyStateView(systemImage: "tray",
                                   title: "No feedback yet",
                                   message: "When your coach or advisor sends guidance, it appears here.")
                } else if shown.isEmpty {
                    EmptyStateView(systemImage: "line.3.horizontal.decrease.circle",
                                   title: filter == .unread ? "No unread messages" : "Nothing here",
                                   message: "Try another filter.")
                } else {
                    ForEach(shown) { message in
                        row(message)
                    }
                }

                supportTeam
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Return Home") { router.openTab(.home) }
            }
        }
        .wtBackPill("Home Dashboard")
        .memberOnly()
    }

    /// One message. A dot shows that it is new.
    private func row(_ message: FeedbackMessage) -> some View {
        Button {
            router.push(.feedback(.details(feedbackID: message.id)))
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Circle()
                    .fill(message.isRead ? Color.clear : WTColor.violet)
                    .frame(width: 10, height: 10)
                    .padding(.top, 6)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        StatusPill(text: message.roleLabel, tint: WTColor.violet)
                        StatusPill(text: message.isRead ? "Read" : "Unread",
                                   tint: message.isRead ? WTColor.textSecondary : WTColor.textPrimary)
                    }
                    Text(message.subject)
                        .font(.body.weight(message.isRead ? .regular : .semibold))
                        .foregroundStyle(WTColor.textPrimary)
                        .multilineTextAlignment(.leading)
                    Text("\(message.senderName) · \(message.area) · \(message.date.relativeText)")
                        .font(.footnote)
                        .foregroundStyle(WTColor.textSecondary)
                    let thread = feedback.replies(to: message.id)
                    if !thread.isEmpty {
                        let hasNew = thread.contains { !$0.isFromMember && !$0.isRead }
                        Text(hasNew ? "New reply" : thread.count == 1 ? "1 reply" : "\(thread.count) replies")
                            .font(.footnote.weight(hasNew ? .semibold : .regular))
                            .foregroundStyle(hasNew ? WTColor.violet : WTColor.textSecondary)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(WTColor.textMuted)
                    .padding(.top, 6)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .wtGlass()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(message.isRead ? "" : "Unread. ")\(message.roleLabel) \(message.senderName): \(message.subject). \(message.date.relativeText)")
    }

    /// The member's coach and advisor.
    private var supportTeam: some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Your support team").wtSectionLabel()
                if feedback.supportTeam.isEmpty {
                    Text("You don't have a coach or advisor yet.").wtSecondaryText()
                }
                ForEach(feedback.supportTeam) { person in
                    if person != feedback.supportTeam.first { WTDivider() }
                    teamRow(name: person.name, role: person.role.title,
                            scope: person.role == .advisor ? "Sees nutrition and wellness only" : "Sees training data only")
                }
            }
        }
    }

    /// One person of the support team.
    private func teamRow(name: String, role: String, scope: String) -> some View {
        HStack(spacing: 12) {
            PersonAvatar(member: Member(id: "staff-" + role, displayName: name, bio: ""), size: 40)
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                Text("\(role) · \(scope)").font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
