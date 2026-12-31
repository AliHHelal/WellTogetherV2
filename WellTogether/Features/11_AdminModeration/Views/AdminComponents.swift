import SwiftUI

// Small reusable pieces for the Admin Moderation screens (Feature 11 · Hussain).

/// High / Normal priority. The word is always shown, with an icon for High, so it never relies on colour alone.
struct PriorityPill: View {
    let priority: Report.Priority

    var body: some View {
        Label(priority.rawValue, systemImage: priority == .high ? "exclamationmark.triangle.fill" : "minus.circle")
            .font(.caption2.weight(.bold))
            .tracking(1)
            .textCase(.uppercase)
            .foregroundStyle(priority == .high ? WTColor.error : WTColor.textSecondary)
            .padding(.horizontal, 10)
            .frame(minHeight: 24)
            .background((priority == .high ? WTColor.error : WTColor.textSecondary).opacity(0.16), in: Capsule())
            .accessibilityLabel("\(priority.rawValue) priority")
    }
}

/// Shows whether a report is open or resolved.
struct ReportStatusPill: View {
    let status: Report.Status

    var body: some View {
        StatusPill(text: status.rawValue, tint: status == .open ? WTColor.orangeText : WTColor.success)
    }
}

/// One report in a list: ID · priority · type · reason · account · time · excerpt.
struct ReportRowCard: View {
    let report: Report
    @Environment(ModerationStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        Button {
            router.push(.admin(.reportDetails(reportID: report.id)))
        } label: {
            WTCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Text(report.displayID).wtSectionLabel()
                        Spacer(minLength: 4)
                        PriorityPill(priority: report.priority)
                        ReportStatusPill(status: report.status)
                    }
                    Text(report.reason).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                    Text("\(report.contentType) · \(store.name(of: report.reportedUserID)) · \(report.date.relativeText)")
                        .wtSecondaryText()
                    Text(report.excerpt)
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                        .multilineTextAlignment(.leading).lineLimit(2)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the report")
    }
}

/// A person avatar for admin screens.
struct AdminAvatar: View {
    let account: ManagedAccount
    var size: CGFloat = 44

    var body: some View {
        PersonAvatar(member: Member(id: account.id, displayName: account.name, bio: ""), size: size)
    }
}

/// Text about the account's status.
extension ManagedAccount {
    /// Until when the account is suspended, or "Active".
    var statusText: String {
        if isSuspended, let until = suspendedUntil { return "Suspended until \(until.dayMonth)" }
        return "Active"
    }
}
