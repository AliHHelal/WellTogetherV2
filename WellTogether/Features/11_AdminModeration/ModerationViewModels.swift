import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Admin Moderation.  OWNER: Hussain Ibrahim (Feature 11)   │
// │                                                                          │
// │ View = layout only · ViewModel = filters, form state, validation,        │
// │ "apply the decision" · ModerationStore = the data, the rules and the     │
// │ append-only audit list. The store is passed into each method.            │
// └──────────────────────────────────────────────────────────────────────────┘

/// The report's priority, ready to show on screen.
extension Report {
    var priorityText: String { priority.rawValue }
    var isHighPriority: Bool { priority == .high }
}

// MARK: - Reported Content (queue)

/// The search and filters of the report list.
@MainActor
@Observable
final class ReportedContentViewModel {
    enum StatusFilter: String, CaseIterable, Hashable { case open = "Open", resolved = "Resolved", all = "All" }
    enum PriorityFilter: String, CaseIterable, Hashable { case all = "Any", high = "High", normal = "Normal" }

    var status: StatusFilter = .open
    var priority: PriorityFilter = .all
    var search = ""

    /// Status and priority filters plus a search over ID, reason, content type, account name and the excerpt.
    /// Newest first. Never changes a report.
    func filtered(_ store: ModerationStore) -> [Report] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return store.reports
            .filter { report in
                switch status {
                case .open: if report.status != .open { return false }
                case .resolved: if report.status != .resolved { return false }
                case .all: break
                }
                switch priority {
                case .all: break
                case .high: if report.priority != .high { return false }
                case .normal: if report.priority != .normal { return false }
                }
                guard !query.isEmpty else { return true }
                return report.displayID.lowercased().contains(query)
                    || report.reason.lowercased().contains(query)
                    || report.contentType.lowercased().contains(query)
                    || report.excerpt.lowercased().contains(query)
                    || store.name(of: report.reportedUserID).lowercased().contains(query)
            }
            .sorted { $0.date > $1.date }
    }
}

// MARK: - Messages to members

/// What people are told about a decision. The admin's private reason and the reporter's identity are never included.
enum ModerationNotices {
    /// One notification to send after a decision.
    struct Notice {
        var memberID: String
        var title: String
        var body: String
    }

    /// Tells the reporter the result, and the reported person unless the report was dismissed.
    static func resolved(_ report: Report, action: ModerationAction, duration: SuspensionDuration) -> [Notice] {
        let content = report.contentType.lowercased()
        var notices: [Notice] = []
        if let reporterID = report.reporterID {
            let outcome: String
            switch action {
            case .removePost: outcome = "We removed the \(content) you reported."
            case .warnUser, .suspendAccount: outcome = "We took action on the account you reported."
            case .dismiss: outcome = "We reviewed the \(content) and it doesn't break our guidelines. You can still block the person."
            }
            notices.append(Notice(memberID: reporterID, title: "Your report \(report.displayID) was reviewed", body: outcome))
        }
        switch action {
        case .removePost:
            notices.append(Notice(memberID: report.reportedUserID, title: "Your \(content) was removed (\(report.displayID))",
                                  body: "It broke our community guidelines: \(report.reason)."))
        case .warnUser:
            notices.append(Notice(memberID: report.reportedUserID, title: "Warning about your \(content) (\(report.displayID))",
                                  body: "It was reported for: \(report.reason). Please read the community guidelines."))
        case .suspendAccount: notices.append(suspended(report.reportedUserID, duration))
        case .dismiss: break
        }
        return notices
    }

    /// The notification about a suspension.
    static func suspended(_ memberID: String, _ duration: SuspensionDuration) -> Notice {
        let end = Calendar.current.date(byAdding: .day, value: duration.days, to: Date()) ?? Date()
        return Notice(memberID: memberID, title: "Your account was suspended until \(end.mediumDate)",
                      body: "An admin suspended your account for \(duration.title).")
    }

    /// The notification when a suspension ends early.
    static func reinstated(_ memberID: String) -> Notice {
        Notice(memberID: memberID, title: "Your account is active again (\(Date().mediumDate))",
               body: "An admin ended your suspension early.")
    }

    /// For the member on this device. Online, ModerationCloudSync sends each notice to its own member.
    static func show(_ notices: [Notice], in notifications: NotificationStore) {
        for notice in notices where notice.memberID == SocialStore.meID {
            notifications.add(AppNotification(kind: .accountNotice, title: notice.title, body: notice.body))
        }
    }
}

// MARK: - Report Details (decision form)

/// The decision form on the report screen.
@MainActor
@Observable
final class ReportDetailsViewModel {
    private(set) var action: ModerationAction?
    var reasonText = ""
    var duration: SuspensionDuration = .sevenDays
    /// True while the confirmation dialog ("Report Details (confirmation)") is open. Nothing is applied yet.
    private(set) var isConfirming = false
    private(set) var showErrors = false

    func choose(_ new: ModerationAction) {
        action = new
    }

    /// "Remove post" is not offered for a profile.
    func availableActions(for report: Report) -> [ModerationAction] {
        ModerationAction.allCases.filter { !($0 == .removePost && report.contentType == "Profile") }
    }

    var actionError: String? {
        showErrors && action == nil ? "Choose what to do with this report." : nil
    }

    /// The message under the reason.
    var reasonError: String? {
        guard showErrors else { return nil }
        let trimmed = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Write the reason for your decision." }
        if trimmed.count < ModerationStore.minReasonLength {
            return "Add a little more detail (at least \(ModerationStore.minReasonLength) characters)."
        }
        if trimmed.count > ModerationStore.maxReasonLength {
            return "Keep the reason under \(ModerationStore.maxReasonLength) characters."
        }
        return nil
    }

    var isValid: Bool { action != nil && ModerationStore.isReasonValid(reasonText) }

    /// "Review & Confirm Action": validates and opens the confirmation. Does NOT apply the decision.
    func review() {
        showErrors = true
        guard isValid else { return }
        isConfirming = true
    }

    func cancelConfirmation() { isConfirming = false }

    /// The text shown in the confirmation dialog.
    func confirmationMessage(for report: Report, accountName: String) -> String {
        guard let action else { return "" }
        let fullReason = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        let reason = fullReason.count > 140 ? String(fullReason.prefix(140)) + "…" : fullReason
        let what: String
        switch action {
        case .removePost: what = "This \(report.contentType.lowercased()) by \(accountName) will be hidden from members. The account stays active."
        case .warnUser: what = "\(accountName) will be sent a warning about this \(report.contentType.lowercased()). The content stays visible and the account stays active."
        case .dismiss: what = "The report will be closed and the content stays visible."
        case .suspendAccount: what = "\(accountName)'s account will be suspended for \(duration.title). The content is not removed."
        }
        return "\(what)\n\nYour reason: “\(reason)”\n\nThe decision is saved to Moderation History with your name and the time. It cannot be edited or deleted."
    }

    /// Applies the decision after the admin confirmed. Returns true when the report was resolved.
    @discardableResult
    func confirm(report: Report, into store: ModerationStore, notifications: NotificationStore) -> Bool {
        guard let action else { return false }
        isConfirming = false
        guard store.resolve(reportID: report.id, action: action, reason: reasonText, suspension: duration) else { return false }
        ModerationNotices.show(ModerationNotices.resolved(report, action: action, duration: duration), in: notifications)
        return true
    }
}

// MARK: - User Management

/// The account list: search, suspend and lift a suspension.
@MainActor
@Observable
final class UserManagementViewModel {
    enum StatusFilter: String, CaseIterable, Hashable { case all = "All", active = "Active", suspended = "Suspended" }

    var search = ""
    var status: StatusFilter = .all

    // Lift suspension dialog (shares `reasonText` and `showErrors` with the suspend dialog; only one is open)
    private(set) var liftTargetID: String?

    /// Opens the window for ending a suspension.
    func openLift(for account: ManagedAccount) {
        guard account.isSuspended else { return }
        cancelSuspend()
        liftTargetID = account.id
    }

    /// Closes the window without a change.
    func cancelLift() {
        liftTargetID = nil
        reasonText = ""
        showErrors = false
    }

    /// Ends the suspension, tells the member and closes the window.
    func confirmLift(into store: ModerationStore, notifications: NotificationStore) {
        showErrors = true
        guard let id = liftTargetID, store.liftSuspension(userID: id, reason: reasonText) else { return }
        ModerationNotices.show([ModerationNotices.reinstated(id)], in: notifications)
        cancelLift()
    }

    // Suspend dialog
    private(set) var suspendTargetID: String?
    var duration: SuspensionDuration = .sevenDays
    var reasonText = ""
    private(set) var showErrors = false

    /// The accounts that match the search and the filter.
    func filtered(_ store: ModerationStore) -> [ManagedAccount] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return store.accounts
            .filter { account in
                switch status {
                case .all: break
                case .active: if account.isSuspended { return false }
                case .suspended: if !account.isSuspended { return false }
                }
                return query.isEmpty
                    || account.name.lowercased().contains(query)
                    || account.email.lowercased().contains(query)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Only member accounts that are not already suspended can be suspended.
    func canSuspend(_ account: ManagedAccount) -> Bool {
        account.role == .member && !account.isSuspended
    }

    var isSuspendDialogOpen: Bool { suspendTargetID != nil }

    /// Opens the window for suspending an account.
    func openSuspend(for account: ManagedAccount) {
        guard canSuspend(account) else { return }
        suspendTargetID = account.id
        duration = .sevenDays
        reasonText = ""
        showErrors = false
    }

    /// Closes the window without a change.
    func cancelSuspend() {
        suspendTargetID = nil
        reasonText = ""
        showErrors = false
    }

    /// The message under the reason.
    var reasonError: String? {
        guard showErrors else { return nil }
        let trimmed = reasonText.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Write the reason for your decision." }
        if trimmed.count < ModerationStore.minReasonLength {
            return "Add a little more detail (at least \(ModerationStore.minReasonLength) characters)."
        }
        return trimmed.count > ModerationStore.maxReasonLength ? "Keep the reason under \(ModerationStore.maxReasonLength) characters." : nil
    }

    /// Confirms the suspension. Returns true when the account was suspended (then the dialog closes).
    func confirmSuspend(into store: ModerationStore, notifications: NotificationStore) -> Bool {
        showErrors = true
        guard let id = suspendTargetID, ModerationStore.isReasonValid(reasonText) else { return false }
        let done = store.suspend(userID: id, reason: reasonText, duration: duration)
        if done {
            ModerationNotices.show([ModerationNotices.suspended(id, duration)], in: notifications)
            cancelSuspend()
        }
        return done
    }
}

// MARK: - Moderation History

/// The search and filters of the decision history.
@MainActor
@Observable
final class ModerationHistoryViewModel {
    enum ActionFilter: String, CaseIterable, Hashable {
        case all = "All", removed = "Removed", warned = "Warned", dismissed = "Dismissed", suspended = "Suspended", lifted = "Lifted"
    }
    enum DateFilter: String, CaseIterable, Hashable {
        case all = "All time", week = "Last 7 days", month = "Last 30 days"
    }

    static let allAdmins = "All admins"

    var search = ""
    var action: ActionFilter = .all
    var date: DateFilter = .all
    var admin = ModerationHistoryViewModel.allAdmins
    /// Set when opened from "View User Audit History".
    var userID: String?

    init(userID: String? = nil) {
        self.userID = userID
    }

    func adminNames(_ store: ModerationStore) -> [String] {
        [Self.allAdmins] + Array(Set(store.audit.map(\.adminName))).sorted()
    }

    /// Read-only: builds a filtered copy of the audit list, newest first.
    func filtered(_ store: ModerationStore) -> [AuditEntry] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        let cutoff: Date? = {
            switch date {
            case .all: return nil
            case .week: return Date().daysAgo(7)
            case .month: return Date().daysAgo(30)
            }
        }()
        return store.audit
            .filter { entry in
                if let userID, entry.targetUserID != userID { return false }
                switch action {
                case .all: break
                case .removed: if !entry.action.hasPrefix("Removed") { return false }
                case .warned: if !entry.action.hasPrefix("Warning") { return false }
                case .dismissed: if !entry.action.hasPrefix("Dismissed") { return false }
                case .suspended: if !entry.action.hasPrefix("Suspended") { return false }
                case .lifted: if !entry.action.hasPrefix("Lifted") { return false }
                }
                if let cutoff, entry.date < cutoff { return false }
                if admin != Self.allAdmins, entry.adminName != admin { return false }
                guard !query.isEmpty else { return true }
                return entry.action.lowercased().contains(query)
                    || entry.reason.lowercased().contains(query)
                    || entry.adminName.lowercased().contains(query)
                    || (entry.reportID.flatMap { store.report(id: $0)?.displayID.lowercased() } ?? "").contains(query)
                    || store.name(of: entry.targetUserID ?? "").lowercased().contains(query)
            }
            .sorted { $0.date > $1.date }
    }

    func clearUserFilter() { userID = nil }
}
