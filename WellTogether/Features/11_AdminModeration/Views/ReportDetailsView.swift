import SwiftUI

// Report Details — Feature 11 · OWNER: Hussain
// Design: Figma "Report Details" (24:3367) and "(confirmation)" (24:3394) · design document page 70.
//
// SPEC (design document, page 70):
//   Evidence review with reasoned action controls. Opening a report never
//   removes content; a separate confirmation dialog is required.
//
// UI elements → what they do:
//   • Header / Back — Returns to the queue → Reported Content.
//   • Report header — Shows ID, status, priority, author, date and reported
//     reason.
//   • Reported content excerpt — Shows the text in context without exposing
//     the reporter.
//   • Decision selector — Chooses an action; destructive choices need
//     confirmation.
//   • Moderation reason — A required rationale stored with the report, admin
//     and timestamp.
//   • Review & Confirm Action button — Opens the confirmation state without
//     applying the decision → Report Details (confirmation dialog).
//   • View Reported User — Inspects the account record → User Management.
//   • Cancel Review button — Returns to the queue unchanged → Reported
//     Content.
//
// One screen, three states: open (decision form) · confirmation dialog · resolved (read-only decision).
// MVVM: ReportDetailsViewModel validates and applies; ModerationStore writes the audit entry.

/// The screen of one report.
struct ReportDetailsView: View {
    let reportID: String

    @Environment(ModerationStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(NotificationStore.self) private var notifications
    @State private var viewModel = ReportDetailsViewModel()

    var body: some View {
        Group {
            if let report = store.report(id: reportID) {
                content(report)
            } else {
                WTScreen(title: "Report Details") {
                    EmptyStateView(systemImage: "flag", title: "Report not found")
                }
            }
        }
        .wtBackPill("Reported Content")
        .adminOnly()
    }

    /// The report, the content and the decision.
    @ViewBuilder
    private func content(_ report: Report) -> some View {
        @Bindable var vm = viewModel
        let account = store.account(id: report.reportedUserID)
        let name = store.name(of: report.reportedUserID)

        WTScreen(title: "Report Details") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                header(report, name: name)
                excerptCard(report)

                if report.status == .open {
                    decisionSection(report)
                } else {
                    resolvedCard(report)
                }

                if account != nil {
                    LinkButton(title: "View Reported User", systemImage: "person.crop.circle") {
                        router.push(.admin(.userAccount(userID: report.reportedUserID)))
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if report.status == .open {
                WTBottomBar {
                    PrimaryButton(title: "Review & Confirm Action", systemImage: "checkmark.shield") {
                        withAnimation(.easeOut(duration: 0.15)) { vm.review() }
                    }
                    LinkButton(title: "Cancel Review") { router.popTo(.admin(.reportedContent)) }
                }
            }
        }
        .overlay {
            if vm.isConfirming, let action = vm.action {
                WTConfirmDialog(
                    title: "Confirm: \(action.title(contentType: report.contentType))?",
                    message: vm.confirmationMessage(for: report, accountName: name),
                    confirmTitle: "Confirm Decision",
                    cancelTitle: "Go Back",
                    onConfirm: {
                        if vm.confirm(report: report, into: store, notifications: notifications) {
                            router.confirm("Decision saved")
                            router.popTo(.admin(.reportedContent))
                        }
                    },
                    onCancel: { withAnimation(.easeOut(duration: 0.15)) { vm.cancelConfirmation() } })
            }
        }
    }

    // MARK: Header + evidence

    /// The report's number, status and reason.
    private func header(_ report: Report, name: String) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text(report.displayID).wtSectionLabel()
                    Spacer(minLength: 4)
                    PriorityPill(priority: report.priority)
                    ReportStatusPill(status: report.status)
                }
                Text(report.reason).wtHeading()
                WTDivider()
                line("Content type", report.contentType)
                line("Author", name)
                line("Reported", report.date.mediumDate)
                line("Previous reports", "\(max(store.reports(about: report.reportedUserID).count - 1, 0))")
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// The words that were reported.
    private func excerptCard(_ report: Report) -> some View {
        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Reported content")
            WTCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("“\(report.excerpt)”")
                        .font(.body).foregroundStyle(WTColor.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !report.details.isEmpty {
                        WTDivider()
                        Text("What the reporter said").wtSectionLabel()
                        Text(report.details).font(.subheadline).foregroundStyle(WTColor.textSecondary)
                    }
                }
            }
            Text("The reporter's identity is not shown. Opening this report does not remove anything. The reporter is told the outcome, not your reason.")
                .font(.footnote).foregroundStyle(WTColor.textSecondary)
        }
    }

    /// One line with a label and a value.
    private func line(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).foregroundStyle(WTColor.textSecondary)
            Spacer(minLength: 12)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }

    // MARK: Decision form (open reports)

    /// The choices, the suspension length and the reason.
    @ViewBuilder
    private func decisionSection(_ report: Report) -> some View {
        @Bindable var vm = viewModel

        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Decision")
            ForEach(vm.availableActions(for: report)) { action in
                DecisionRow(action: action, contentType: report.contentType, isSelected: vm.action == action) {
                    vm.choose(action)
                }
            }
            if let error = vm.actionError {
                Text(error).font(.footnote).foregroundStyle(WTColor.error)
            }

            if vm.action == .suspendAccount {
                SectionLabel("Suspension length").padding(.top, WTSpace.xs)
                HStack(spacing: 8) {
                    ForEach(SuspensionDuration.allCases) { option in
                        SelectableChip(title: option.title, isSelected: vm.duration == option) {
                            vm.duration = option
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                WTTextArea(title: "Moderation reason", text: $vm.reasonText,
                           prompt: "Explain your decision. It is saved with your name and the time.",
                           lines: 3...6,
                           footnote: "Required · \(vm.reasonText.count)/\(ModerationStore.maxReasonLength)")
                if let error = vm.reasonError {
                    Text(error).font(.footnote).foregroundStyle(WTColor.error)
                }
            }
            .padding(.top, WTSpace.xs)
        }
    }

    // MARK: Resolved (read-only)

    /// The decision that was made, for a closed report.
    private func resolvedCard(_ report: Report) -> some View {
        let decision = store.decision(for: report.id)
        return VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Decision recorded")
            WTCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text(report.resolution ?? decision?.action ?? "Resolved").wtHeading()
                    if let decision {
                        Text(decision.reason).font(.body).foregroundStyle(WTColor.textPrimary)
                        WTDivider()
                        line("By", decision.adminName)
                        line("When", decision.date.mediumDate)
                        if !decision.detail.isEmpty { line("Length", decision.detail) }
                    }
                }
            }
            InlineMessage(text: "This report is resolved. Decisions are saved in Moderation History and cannot be changed.", kind: .info)
        }
    }
}

// MARK: - One decision option

/// One choice with its explanation.
private struct DecisionRow: View {
    let action: ModerationAction
    let contentType: String
    let isSelected: Bool
    let tap: () -> Void

    var body: some View {
        Button(action: tap) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? WTColor.orange : WTColor.textMuted)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Image(systemName: action.symbol).foregroundStyle(action.isDestructive ? WTColor.error : WTColor.textSecondary)
                        Text(action.title(contentType: contentType))
                            .font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                    }
                    Text(action.explanation(contentType: contentType))
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                        .multilineTextAlignment(.leading)
                    if action.isDestructive {
                        Text("Asks you to confirm").font(.caption.weight(.semibold)).foregroundStyle(WTColor.textMuted)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .wtGlass(radius: WTRadius.control)
            .overlay {
                if isSelected {
                    RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous)
                        .strokeBorder(WTColor.orange, lineWidth: 1.5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
