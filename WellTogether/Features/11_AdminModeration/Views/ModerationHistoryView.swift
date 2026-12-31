import SwiftUI

// Moderation History — Feature 11 · OWNER: Hussain
// Design: Figma "Moderation History" (24:3594) · design document page 72.
//
// SPEC (design document, page 72):
//   A read-only audit list of moderation decisions with the recorded
//   rationale.
//
// UI elements → what they do:
//   • Header / Back — Returns to the dashboard → Admin Dashboard.
//   • Audit filters — Filter by date, action or acting admin.
//   • Search audit — Searches decisions without modifying them.
//   • Audit entries — Expand in place to show the immutable record and reason.
//   • Return to Report Queue button — Opens the updated queue → Reported Content.
//
// Read-only: ModerationStore.audit has no edit or delete method, and this screen has no edit control.
// Opened from User Management → View User Audit History, it shows only that account's entries.

/// The screen with all decisions.
struct ModerationHistoryView: View {
    /// Show only the decisions about this account (nil = everyone).
    var filterUserID: String? = nil

    @Environment(ModerationStore.self) private var store
    @Environment(Router.self) private var router
    @State private var viewModel = ModerationHistoryViewModel()
    @State private var expandedID: String?
    @State private var didApplyFilter = false

    var body: some View {
        @Bindable var vm = viewModel
        let entries = vm.filtered(store)

        WTScreen(title: "Moderation History", subtitle: "A read-only record of every decision.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if let userID = vm.userID {
                    InlineMessage(text: "Showing decisions about \(store.name(of: userID)) only.", kind: .info)
                    LinkButton(title: "Show all decisions", systemImage: "list.bullet") { vm.clearUserFilter() }
                }

                WTSearchField(text: $vm.search, prompt: "Search decisions")
                FilterChips(options: ModerationHistoryViewModel.ActionFilter.allCases, selection: $vm.action) { $0.rawValue }

                FormRow(title: "Date") {
                    Picker("Date", selection: $vm.date) {
                        ForEach(ModerationHistoryViewModel.DateFilter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .labelsHidden()
                    .tint(WTColor.orangeText)
                }
                FormRow(title: "Acting admin") {
                    Picker("Acting admin", selection: $vm.admin) {
                        ForEach(vm.adminNames(store), id: \.self) { Text($0).tag($0) }
                    }
                    .labelsHidden()
                    .tint(WTColor.orangeText)
                }

                if entries.isEmpty {
                    EmptyStateView(systemImage: "clock.arrow.circlepath",
                                   title: store.audit.isEmpty ? "No decisions yet" : "No decisions match",
                                   message: store.audit.isEmpty ? "Decisions appear here once reports are resolved." : "Try another filter or search.")
                } else {
                    Text("\(entries.count) decision\(entries.count == 1 ? "" : "s")")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    ForEach(entries) { entry in
                        AuditEntryCard(entry: entry, isExpanded: expandedID == entry.id) {
                            withAnimation(.snappy) { expandedID = expandedID == entry.id ? nil : entry.id }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Return to Report Queue", systemImage: "flag.fill") {
                    router.popTo(.admin(.reportedContent))
                }
            }
        }
        .wtBackPill("Admin Dashboard")
        .task {
            if !didApplyFilter {
                didApplyFilter = true
                viewModel.userID = filterUserID
            }
        }
        .adminOnly()
    }
}

// MARK: - One audit entry (expands in place; no edit controls)

/// One decision. Pressing it shows the details.
private struct AuditEntryCard: View {
    let entry: AuditEntry
    let isExpanded: Bool
    let toggle: () -> Void

    @Environment(ModerationStore.self) private var store

    var body: some View {
        Button(action: toggle) {
            WTCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: symbol).foregroundStyle(tint)
                        Text(entry.action).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                        Spacer(minLength: 8)
                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.textMuted)
                    }
                    Text(summaryLine).wtSecondaryText()

                    if isExpanded {
                        WTDivider()
                        Text("Reason recorded").wtSectionLabel()
                        Text(entry.reason)
                            .font(.body).foregroundStyle(WTColor.textPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        detail("Decided by", entry.adminName)
                        detail("When", entry.date.formatted(date: .abbreviated, time: .shortened))
                        if let reportID = entry.reportID, let report = store.report(id: reportID) {
                            detail("Report", "\(report.displayID) · \(report.reason)")
                        }
                        if let userID = entry.targetUserID { detail("Account", store.name(of: userID)) }
                        if !entry.detail.isEmpty { detail("Length", entry.detail) }
                        Label("Read-only record. It cannot be edited or deleted.", systemImage: "lock.fill")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .accessibilityHint("Shows or hides the recorded reason")
    }

    /// The person, the time and the admin in one line.
    private var summaryLine: String {
        var parts: [String] = []
        if let userID = entry.targetUserID { parts.append(store.name(of: userID)) }
        parts.append(entry.date.relativeText)
        parts.append("by \(entry.adminName)")
        return parts.joined(separator: " · ")
    }

    /// One line with a label and a value.
    private func detail(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label).font(.subheadline).foregroundStyle(WTColor.textSecondary)
            Spacer(minLength: 12)
            Text(value).font(.subheadline.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }

    /// The icon of the decision.
    private var symbol: String {
        if entry.action.hasPrefix("Removed") { return "trash" }
        if entry.action.hasPrefix("Dismissed") { return "xmark.circle" }
        if entry.action.hasPrefix("Warning") { return "exclamationmark.triangle" }
        return "person.fill.xmark"
    }

    /// The colour of the decision.
    private var tint: Color {
        if entry.action.hasPrefix("Dismissed") { return WTColor.textSecondary }
        if entry.action.hasPrefix("Warning") { return WTColor.orangeText }
        return WTColor.error
    }
}
