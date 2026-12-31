import SwiftUI

// Shared layout for the two staff workspaces (Feature 10 · Sayed Hadi).
// Design: Figma "Fitness Coach Dashboard" and "Advisor Dashboard" · design document pages 62–63.
// The layout only receives prepared rows — each dashboard builds its rows from ITS OWN permitted data.

/// One member in the staff list.
struct StaffMemberRow: Identifiable, Hashable {
    let id: String
    let name: String
    let detail: String
    let reviewDue: Bool
    var unreadReplies: Int = 0
}

/// The dashboard that coaches and advisors share.
struct StaffWorkspace: View {
    let context: StaffContext
    let rows: [StaffMemberRow]
    @Binding var query: String
    let onOpen: (String) -> Void
    let onLogOut: () -> Void

    private var assignedCount: Int { rows.count }

    var body: some View {
        WTScreen(title: context == .coach ? "Fitness Coach Workspace" : "Advisor Workspace") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                HStack(spacing: 8) {
                    InfoPill(text: context == .coach ? "Fitness Coach" : "Advisor",
                             systemImage: context == .coach ? "figure.strengthtraining.traditional" : "leaf.fill",
                             tint: WTColor.violet)
                    InfoPill(text: "Assigned members only", systemImage: "person.2.fill")
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Today's overview").wtSectionLabel()
                        HStack(alignment: .top, spacing: WTSpace.xl) {
                            StatBlock(label: "Assigned", value: "\(assignedCount)", unit: "members")
                            StatBlock(label: "Reviews due", value: "\(rows.filter(\.reviewDue).count)",
                                      tint: WTColor.violet)
                            Spacer(minLength: 0)
                        }
                    }
                }
                .accessibilityElement(children: .combine)

                InlineMessage(text: context == .coach
                              ? "You see training data only. Meal diaries and wellness check-ins are never shown."
                              : "You see nutrition and wellness data only. Workout sets and loads are never shown.",
                              kind: .info)

                Text("A review is due when you haven't sent a member feedback for \(FeedbackStore.reviewIntervalDays) days.")
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)

                WTSearchField(text: $query, prompt: "Search assigned members")

                let shown = filtered
                if shown.isEmpty {
                    EmptyStateView(systemImage: "person.crop.circle.badge.questionmark",
                                   title: rows.isEmpty ? "No assigned members" : "No matches",
                                   message: rows.isEmpty ? "Members appear here once they are assigned to you."
                                                         : "Only members assigned to you can be found here.")
                } else {
                    ForEach(shown) { row in
                        memberRow(row)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: context == .coach ? "Review Training" : "Review Wellness",
                              isEnabled: !rows.isEmpty) {
                    if let next = rows.first(where: \.reviewDue) ?? rows.first { onOpen(next.id) }
                }
                DestructiveButton(title: "Log Out", systemImage: "rectangle.portrait.and.arrow.right", action: onLogOut)
            }
        }
    }

    /// The members whose name matches the search.
    private var filtered: [StaffMemberRow] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return rows }
        return rows.filter { $0.name.lowercased().contains(q) }
    }

    /// One member. Pressing it opens the progress screen.
    private func memberRow(_ row: StaffMemberRow) -> some View {
        Button {
            onOpen(row.id)
        } label: {
            HStack(spacing: 12) {
                PersonAvatar(member: Member(id: row.id, displayName: row.name, bio: ""))
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name).font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                    Text(row.detail).font(.footnote).foregroundStyle(WTColor.textSecondary)
                    if row.unreadReplies > 0 {
                        Text(row.unreadReplies == 1 ? "1 new reply" : "\(row.unreadReplies) new replies")
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.violet)
                    }
                }
                Spacer(minLength: 8)
                if row.reviewDue {
                    StatusPill(text: "Review due", tint: WTColor.violet)
                }
                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .wtGlass()
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens their progress")
    }
}

/// "Coach view: training data only" / "Advisor view: nutrition and wellness only".
struct StaffScopePill: View {
    let context: StaffContext

    var body: some View {
        InfoPill(text: context == .coach ? "Coach view: training data only" : "Advisor view: nutrition and wellness only",
                 systemImage: "eye", tint: WTColor.violet)
            .accessibilityLabel(context == .coach ? "Coach view. Training data only."
                                                  : "Advisor view. Nutrition and wellness data only.")
    }
}
