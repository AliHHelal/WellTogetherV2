import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ModerationStore — reported content + the audit trail.                    │
// │ OWNER: Hussain Ibrahim (Feature 11).                                     │
// │                                                                          │
// │ RULES (design doc):                                                      │
// │  • Opening a report NEVER removes content.                               │
// │  • Every decision needs a reason AND a confirmation step.                │
// │  • Removing a post and suspending an account are SEPARATE actions.       │
// │  • The audit history is read-only: `audit` is private(set) and there is  │
// │    no method that edits or deletes an entry.                             │
// │                                                                          │
// │ Other features:                                                          │
// │  • Report buttons (Feature 7) call `submit(report:)`.                    │
// │  • Feeds hide posts an admin removed: `isRemoved(_ postID:)`.            │
// │ Demo mode saves to UserDefaults. Online, changes go through `onCloud`    │
// │ and ModerationCloudSync shows what the database has.                     │
// └──────────────────────────────────────────────────────────────────────────┘

/// One report about a post, comment or member.
struct Report: Identifiable, Codable, Hashable {
    enum Priority: String, Codable, Hashable { case high = "High", normal = "Normal" }
    enum Status: String, Codable, Hashable { case open = "Open", resolved = "Resolved" }

    var id: String
    var contentType: String      // "Post", "Comment", "Profile"
    var reason: String           // the reporter's chosen reason, e.g. "Harassment"
    var priority: Priority
    var status: Status
    var reportedUserID: String
    var excerpt: String
    var date: Date
    /// The reported post (so "Remove post" can hide it everywhere). nil for profiles and demo data.
    var postID: String? = nil
    /// Extra words from the reporter. Never shown together with the reporter's identity.
    var details: String = ""
    /// Who sent the report, only so they can be told the outcome. NEVER show it on an admin screen.
    var reporterID: String? = nil
    /// What the admin decided, once resolved ("Removed post", "Dismissed report", "Suspended account").
    var resolution: String? = nil
}

/// One decision in the history. It cannot be changed later.
struct AuditEntry: Identifiable, Codable, Hashable {
    var id: String
    var reportID: String?
    var action: String           // "Removed post", "Dismissed report", "Suspended account"
    var reason: String
    var adminName: String
    var date: Date
    /// The account the decision was about (for "View User Audit History").
    var targetUserID: String? = nil
    /// Extra facts, e.g. "7 days" for a suspension.
    var detail: String = ""
}

/// The decision an admin can take on a report.
enum ModerationAction: String, Codable, CaseIterable, Identifiable, Hashable {
    case removePost
    case warnUser
    case dismiss
    case suspendAccount

    var id: String { rawValue }

    /// The name of the choice.
    func title(contentType: String) -> String {
        switch self {
        case .removePost: return "Remove \(contentType.lowercased())"
        case .warnUser: return "Warn user"
        case .dismiss: return "Dismiss report"
        case .suspendAccount: return "Suspend account"
        }
    }

    /// How the decision is written in the history.
    func auditLabel(contentType: String) -> String {
        switch self {
        case .removePost: return "Removed \(contentType.lowercased())"
        case .warnUser: return "Warning sent"
        case .dismiss: return "Dismissed report"
        case .suspendAccount: return "Suspended account"
        }
    }

    /// Explains what the choice will do.
    func explanation(contentType: String) -> String {
        switch self {
        case .removePost: return "Hides this \(contentType.lowercased()) from members. The account is not suspended."
        case .warnUser: return "Sends the author a warning. The content stays visible and the account stays active."
        case .dismiss: return "Keeps the content. The report is closed as not against the guidelines."
        case .suspendAccount: return "Blocks the account for a set time. The content is not removed."
        }
    }

    /// The icon of the choice.
    var symbol: String {
        switch self {
        case .removePost: return "trash"
        case .warnUser: return "exclamationmark.triangle"
        case .dismiss: return "xmark.circle"
        case .suspendAccount: return "person.fill.xmark"
        }
    }

    var isDestructive: Bool { self == .removePost || self == .suspendAccount }
}

/// How long a suspension can last.
enum SuspensionDuration: Int, Codable, CaseIterable, Identifiable, Hashable {
    case oneDay = 1
    case sevenDays = 7
    case thirtyDays = 30

    var id: Int { rawValue }
    var days: Int { rawValue }
    var title: String { self == .oneDay ? "1 day" : "\(rawValue) days" }
}

/// An account as the admin sees it (name, role, status, join date).
struct ManagedAccount: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var email: String
    var role: UserRole
    var joinedDate: Date
    var suspendedUntil: Date? = nil

    var isSuspended: Bool { (suspendedUntil ?? .distantPast) > Date() }
}

/// The report number as shown on screen.
extension Report {
    /// "REP-001"
    var displayID: String {
        let digits = id.split(separator: "-").last.flatMap { Int($0) }
        return digits.map { String(format: "REP-%03d", $0) } ?? id.uppercased()
    }
}

/// What the signed-in person did. ModerationCloudSync turns it into database writes.
enum ModerationChange {
    case reported(Report)
    case resolved(Report, ModerationAction, SuspensionDuration, AuditEntry)
    case suspended(userID: String, SuspensionDuration, AuditEntry)
    case lifted(userID: String, AuditEntry)
}

/// Keeps the reports, the decisions and the accounts.
@Observable
final class ModerationStore {
    /// Saved with every decision. Online it is the signed-in admin's name.
    @ObservationIgnored var adminName = "Admin Yusuf"
    /// Online only. nil in demo mode.
    @ObservationIgnored var onCloud: ((ModerationChange) -> Void)?
    static let minReasonLength = 10
    static let maxReasonLength = 500

    private(set) var reports: [Report]
    /// Append-only. There is intentionally no way to change or delete an entry.
    private(set) var audit: [AuditEntry]
    private(set) var accounts: [ManagedAccount]
    private(set) var removedPostIDs: Set<String>

    private static let key = "moderation.v1"

    /// What is saved on the device.
    private struct Snapshot: Codable {
        var reports: [Report]
        var audit: [AuditEntry]
        var accounts: [ManagedAccount]
        var removed: Set<String>
    }

    /// Online the lists start empty and Firestore fills them. Demo mode uses sample reports.
    init() {
        guard Persistence.usesDemoData else {
            reports = []
            audit = []
            accounts = []
            removedPostIDs = []
            return
        }
        if let saved = Persistence.load(Snapshot.self, key: Self.key) {
            reports = saved.reports
            audit = saved.audit
            accounts = saved.accounts
            removedPostIDs = saved.removed
        } else {
            reports = ModerationSeed.reports()
            audit = ModerationSeed.audit()
            accounts = ModerationSeed.accounts()
            removedPostIDs = []
            persist()
        }
        // The member on this device is an account too, so an admin can find, suspend and reinstate it.
        if !accounts.contains(where: { $0.id == SocialStore.meID }) {
            accounts.append(ManagedAccount(id: SocialStore.meID, name: "Alex", email: "member@welltogether.app",
                                           role: .member, joinedDate: Date().daysAgo(30)))
            persist()
        }
    }

    // Show what the database has. Never sent back.
    func apply(reports remote: [Report]) { reports = remote }
    func apply(audit remote: [AuditEntry]) { audit = remote }
    func apply(accounts remote: [ManagedAccount]) { accounts = remote }
    func apply(removedPostIDs remote: Set<String>) { removedPostIDs = remote }

    // MARK: Lookups

    func report(id: String) -> Report? { reports.first { $0.id == id } }
    var openReports: [Report] { reports.filter { $0.status == .open } }
    var highPriorityOpenReports: [Report] { openReports.filter { $0.priority == .high } }

    /// Reports closed today (a decision on a report, not a stand-alone suspension).
    var resolvedTodayCount: Int {
        audit.filter { $0.reportID != nil && Calendar.current.isDateInToday($0.date) }.count
    }
    var suspendedAccountCount: Int { accounts.filter(\.isSuspended).count }

    /// Newest first.
    func newestReports(_ limit: Int, status: Report.Status? = nil) -> [Report] {
        reports.filter { status == nil || $0.status == status }
            .sorted { $0.date > $1.date }
            .prefix(limit).map { $0 }
    }

    func account(id: String) -> ManagedAccount? { accounts.first { $0.id == id } }
    func name(of userID: String) -> String { account(id: userID)?.name ?? "Member" }

    func reports(about userID: String) -> [Report] { reports.filter { $0.reportedUserID == userID } }
    func openReportCount(for userID: String) -> Int {
        reports.filter { $0.reportedUserID == userID && $0.status == .open }.count
    }

    func isRemoved(_ postID: String) -> Bool { removedPostIDs.contains(postID) }

    /// When the account's suspension ends, or nil if it is not suspended. RootView checks this for the signed-in member.
    func activeSuspension(for userID: String) -> Date? {
        guard let account = account(id: userID), account.isSuspended else { return nil }
        return account.suspendedUntil
    }

    func auditEntries(for userID: String) -> [AuditEntry] { audit.filter { $0.targetUserID == userID } }

    /// The decision recorded for a report (newest entry), shown on a resolved report.
    func decision(for reportID: String) -> AuditEntry? {
        audit.filter { $0.reportID == reportID }.max { $0.date < $1.date }
    }

    // MARK: Reports from members (used by Sayed's report buttons)

    /// High priority for harm-related reasons, normal for the rest.
    static func priority(forReason reason: String) -> Report.Priority {
        let urgent = ["harass", "threat", "hate", "self-harm", "violence", "unsafe", "impersonat", "misleading"]
        let lower = reason.lowercased()
        return urgent.contains { lower.contains($0) } ? .high : .normal
    }

    /// Adds a member's report to the queue. The same open report (same post, or same text from the same
    /// account) is only queued once. Returns false when it was a duplicate.
    @discardableResult
    func submit(report: Report) -> Bool {
        let duplicate = reports.contains { existing in
            existing.status == .open && existing.reportedUserID == report.reportedUserID
                && ((report.postID != nil && existing.postID == report.postID)
                    || (existing.contentType == report.contentType && existing.excerpt == report.excerpt))
        }
        guard !duplicate else { return false }
        var new = report
        new.status = .open
        if new.id.isEmpty {
            // Online, two people can report at the same moment, so the id can't be a counter.
            new.id = "rep-" + (onCloud == nil ? "\(nextReportNumber())" : UUID().uuidString.prefix(8).lowercased())
        }
        reports.append(new)
        persist()
        onCloud?(.reported(new))
        return true
    }

    /// Convenience for report buttons: builds the report with an automatic priority.
    @discardableResult
    func submit(contentType: String, reason: String, details: String = "", postID: String? = nil,
                reportedUserID: String, excerpt: String, reporterID: String? = SocialStore.meID) -> Bool {
        submit(report: Report(id: "", contentType: contentType, reason: reason,
                              priority: Self.priority(forReason: reason), status: .open,
                              reportedUserID: reportedUserID, excerpt: excerpt, date: Date(),
                              postID: postID, details: details, reporterID: reporterID))
    }

    // MARK: Decisions (every one needs a reason and writes an audit entry)

    /// True when the reason is long enough and not too long.
    static func isReasonValid(_ reason: String) -> Bool {
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= minReasonLength && trimmed.count <= maxReasonLength
    }

    /// Resolves an open report with one decision. Returns false (and changes nothing) if the report is not
    /// open or the reason is missing/too short.
    /// `removePost` hides the content only; `suspendAccount` suspends the account only. They are separate.
    @discardableResult
    func resolve(reportID: String, action: ModerationAction, reason: String,
                 suspension: SuspensionDuration = .sevenDays) -> Bool {
        guard Self.isReasonValid(reason),
              let index = reports.firstIndex(where: { $0.id == reportID }),
              reports[index].status == .open else { return false }

        let report = reports[index]
        var detail = ""
        switch action {
        case .removePost:
            if let postID = report.postID { removedPostIDs.insert(postID) }
        case .warnUser, .dismiss:
            break
        case .suspendAccount:
            applySuspension(to: report.reportedUserID, duration: suspension)
            detail = suspension.title
        }

        reports[index].status = .resolved
        let label = action.auditLabel(contentType: report.contentType)
        reports[index].resolution = label
        let entry = appendAudit(reportID: reportID, action: label, reason: reason,
                                targetUserID: report.reportedUserID, detail: detail)
        persist()
        onCloud?(.resolved(reports[index], action, suspension, entry))
        return true
    }

    /// Suspends an account from User Management (no report needed). Needs a reason and a duration.
    @discardableResult
    func suspend(userID: String, reason: String, duration: SuspensionDuration) -> Bool {
        guard Self.isReasonValid(reason),
              let account = account(id: userID), account.role == .member, !account.isSuspended else { return false }
        applySuspension(to: userID, duration: duration)
        let entry = appendAudit(reportID: nil, action: ModerationAction.suspendAccount.auditLabel(contentType: ""),
                                reason: reason, targetUserID: userID, detail: duration.title)
        persist()
        onCloud?(.suspended(userID: userID, duration, entry))
        return true
    }

    /// Ends a suspension early. Needs a reason and is audited like every other decision.
    @discardableResult
    func liftSuspension(userID: String, reason: String) -> Bool {
        guard Self.isReasonValid(reason),
              let index = accounts.firstIndex(where: { $0.id == userID }), accounts[index].isSuspended else { return false }
        accounts[index].suspendedUntil = nil
        let entry = appendAudit(reportID: nil, action: "Lifted suspension", reason: reason, targetUserID: userID, detail: "")
        persist()
        onCloud?(.lifted(userID: userID, entry))
        return true
    }

    // MARK: Private

    /// Suspends the account from now until the end date.
    private func applySuspension(to userID: String, duration: SuspensionDuration) {
        guard let index = accounts.firstIndex(where: { $0.id == userID }) else { return }
        accounts[index].suspendedUntil = Calendar.current.date(byAdding: .day, value: duration.days, to: Date())
    }

    private func appendAudit(reportID: String?, action: String, reason: String,
                             targetUserID: String?, detail: String) -> AuditEntry {
        let entry = AuditEntry(id: "au-" + UUID().uuidString.prefix(8).lowercased(),
                               reportID: reportID, action: action,
                               reason: reason.trimmingCharacters(in: .whitespacesAndNewlines),
                               adminName: adminName, date: Date(), targetUserID: targetUserID, detail: detail)
        audit.append(entry)
        return entry
    }

    /// The next free number for a report.
    private func nextReportNumber() -> Int {
        let numbers = reports.compactMap { $0.id.split(separator: "-").last.flatMap { Int($0) } }
        return (numbers.max() ?? 0) + 1
    }

    /// Saves on the device.
    private func persist() {
        Persistence.save(Snapshot(reports: reports, audit: audit, accounts: accounts, removed: removedPostIDs),
                         key: Self.key)
    }
}

// MARK: - Seed data

/// Sample reports, decisions and accounts for demo mode.
enum ModerationSeed {
    /// The sample reports.
    static func reports() -> [Report] {
        let now = Date()
        return [
            Report(id: "rep-1", contentType: "Post", reason: "Harassment", priority: .high, status: .open,
                   reportedUserID: "u-hamad",
                   excerpt: "You call that a workout? Quit embarrassing yourself and leave this group.",
                   date: now.daysAgo(0), postID: "gp-8",
                   details: "They insulted another member after their first post."),
            Report(id: "rep-2", contentType: "Comment", reason: "Spam", priority: .normal, status: .open,
                   reportedUserID: "u-khalil",
                   excerpt: "50% off supplements today only!! Click the link in my bio now!!!",
                   date: now.daysAgo(1), details: "The same comment was posted on several posts."),
            Report(id: "rep-3", contentType: "Profile", reason: "Inappropriate bio", priority: .normal, status: .resolved,
                   reportedUserID: "u-mariam", excerpt: "Beginner swimmer. Here to learn and keep moving.",
                   date: now.daysAgo(4), resolution: "Dismissed report"),
            Report(id: "rep-4", contentType: "Post", reason: "Misleading health claim", priority: .high, status: .open,
                   reportedUserID: "u-yousif",
                   excerpt: "This tea fixes anxiety in a week, so you can stop everything else you are taking.",
                   date: now.daysAgo(1), postID: "gp-7",
                   details: "Tells people to stop their treatment."),
            Report(id: "rep-5", contentType: "Comment", reason: "Offensive language", priority: .normal, status: .open,
                   reportedUserID: "u-layla",
                   excerpt: "That is the dumbest advice I have ever read, delete your account.",
                   date: now.daysAgo(2)),
            Report(id: "rep-6", contentType: "Post", reason: "Spam", priority: .normal, status: .resolved,
                   reportedUserID: "u-khalil",
                   excerpt: "Join my paid group chat for guaranteed results. DM me.",
                   date: now.daysAgo(7), resolution: "Removed post"),
            Report(id: "rep-7", contentType: "Profile", reason: "Impersonation", priority: .high, status: .open,
                   reportedUserID: "u-hamad", excerpt: "Official WellTogether coach. Send me your details for a free plan.",
                   date: now.daysAgo(0)),
        ]
    }

    /// The sample decisions.
    static func audit() -> [AuditEntry] {
        let now = Date()
        return [
            AuditEntry(id: "au-1", reportID: "rep-3", action: "Dismissed report",
                       reason: "Bio did not break community guidelines.", adminName: "Admin Yusuf",
                       date: now.daysAgo(3), targetUserID: "u-mariam"),
            AuditEntry(id: "au-2", reportID: "rep-6", action: "Removed post",
                       reason: "Advertising a paid chat is spam under rule 4.", adminName: "Admin Yusuf",
                       date: now.daysAgo(6), targetUserID: "u-khalil"),
            AuditEntry(id: "au-3", reportID: nil, action: "Suspended account",
                       reason: "Repeated rude replies after two reminders.", adminName: "Admin Yusuf",
                       date: now.daysAgo(14), targetUserID: "u-hamad", detail: "7 days"),
        ]
    }

    /// The sample accounts.
    static func accounts() -> [ManagedAccount] {
        let now = Date()
        let members: [(String, String, Int)] = [
            ("u-omar", "Omar Ali", 210), ("u-sara", "Sara Khalid", 190), ("u-noor", "Noor Hasan", 170),
            ("u-yousif", "Yousif Ahmed", 25), ("u-layla", "Layla Mahmood", 60), ("u-hamad", "Hamad Saleh", 120),
            ("u-mariam", "Mariam Jaber", 95), ("u-khalil", "Khalil Fakhro", 80),
        ]
        var result = members.map { id, name, daysAgo in
            ManagedAccount(id: id, name: name,
                           email: name.lowercased().replacingOccurrences(of: " ", with: ".") + "@welltogether.app",
                           role: .member, joinedDate: now.daysAgo(daysAgo))
        }
        result.append(ManagedAccount(id: "staff-coach", name: "Coach Rana", email: "coach@welltogether.app",
                                     role: .fitnessCoach, joinedDate: now.daysAgo(300)))
        result.append(ManagedAccount(id: "staff-advisor", name: "Advisor Dana", email: "advisor@welltogether.app",
                                     role: .advisor, joinedDate: now.daysAgo(300)))
        result.append(ManagedAccount(id: "staff-admin", name: "Admin Yusuf", email: "admin@welltogether.app",
                                     role: .admin, joinedDate: now.daysAgo(365)))
        return result
    }
}
