import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ModerationCloudSync — reports, decisions and suspensions, online.        │
// │ OWNER: Hussain Ibrahim (Admin Moderation)                                │
// │                                                                          │
// │  reports/{id}           the reporter and admins                          │
// │  moderationAudit/{id}   admins only; can be added, never changed         │
// │  suspensions/{uid}      the person and admins; stops them posting        │
// │  removedContent/{id}    everyone, so all phones hide the same posts      │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps reports, decisions and suspensions the same for everyone.
final class ModerationCloudSync: FeatureSync {
    struct SuspensionDocument: Codable { var until: Date }
    struct RemovedDocument: Codable { var removedAt: Date }

    private let env: AppEnvironment
    private let context: CloudContext
    private var uid: String { context.uid }
    private var store: ModerationStore { env.moderation }

    private var listeners: [CloudListener] = []
    private var people: [(id: String, value: AccountDocument)] = []
    private var suspendedUntil: [String: Date] = [:]
    private var reportIDs: [String] = []

    /// Nothing is loaded until start() is called.
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
    }

    /// An admin loads every report. A member loads only their own.
    func start() {
        guard context.role == .member || context.role == .admin else { return }
        store.adminName = context.displayName

        let reports = context.role == .admin ? CloudQuery(path: "reports")
                                             : CloudQuery(path: "reports", filters: [.equal("reporterID", uid)])
        listeners.append(context.watch(reports, as: Report.self) { [weak self] found in
            guard let self else { return }
            reportIDs = found.map(\.id)
            store.apply(reports: found.map { $0.value.with(ids: self.context.local) })
        })
        listeners.append(context.watch(CloudQuery(path: "removedContent"), as: RemovedDocument.self) { [weak self] in
            self?.store.apply(removedPostIDs: Set($0.map(\.id)))
        })
        // A member may only read their own.
        let suspensions = context.role == .admin ? "suspensions" : "suspensions/\(uid)"
        listeners.append(context.watch(CloudQuery(path: suspensions), as: SuspensionDocument.self) { [weak self] found in
            guard let self else { return }
            suspendedUntil = Dictionary(found.map { ($0.id, $0.value.until) }, uniquingKeysWith: { _, last in last })
            showAccounts()
        })
        if context.role == .admin { watchAdminLists() }
        store.onCloud = { [weak self] in self?.send($0) }
    }

    /// Stops listening for changes.
    func stop() {
        listeners.forEach { $0.stop() }
        listeners = []
        store.onCloud = nil
    }

    /// Loads the accounts and the decision history. Admins only.
    private func watchAdminLists() {
        listeners.append(context.watch(CloudQuery(path: "users"), as: AccountDocument.self) { [weak self] in
            self?.people = $0
            self?.showAccounts()
        })
        listeners.append(context.watch(CloudQuery(path: "moderationAudit", limit: 1_000), as: AuditEntry.self) { [weak self] in
            self?.store.apply(audit: $0.map(\.value))
        })
    }

    /// Joins each account with its suspension.
    private func showAccounts() {
        guard context.role == .admin else {
            // The member's own account is all RootView needs to show "Account Suspended".
            store.apply(accounts: [ManagedAccount(id: SocialStore.meID, name: context.displayName, email: "", role: .member,
                                                  joinedDate: Date(), suspendedUntil: suspendedUntil[uid])])
            return
        }
        store.apply(accounts: people.map { id, account in
            ManagedAccount(id: context.local(id), name: account.displayName, email: account.email, role: account.role ?? .member,
                           joinedDate: account.joinedDate, suspendedUntil: suspendedUntil[id])
        })
    }

    // MARK: Sending reports and decisions

    /// Sends a new report or an admin's decision to Firestore.
    private func send(_ change: ModerationChange) {
        switch change {
        case .reported(let report):
            guard let fields = CloudCoder.encode(report.with(ids: context.cloud)) else { return }
            context.send([.set("reports/\(report.id)", fields)])

        case .resolved(let report, let action, let duration, let entry):
            var writes: [CloudWrite] = [.update("reports/\(report.id)", [
                "status": report.status.rawValue, "resolution": report.resolution ?? entry.action,
            ])]
            if action == .removePost, let postID = report.postID {
                writes.append(.set("removedContent/\(postID)", ["removedAt": CloudValue.serverTime]))
            }
            if action == .suspendAccount { writes.append(suspension(of: report.reportedUserID, duration)) }
            decide(writes, entry, notices: ModerationNotices.resolved(report, action: action, duration: duration))

        case .suspended(let userID, let duration, let entry):
            decide([suspension(of: userID, duration)], entry, notices: [ModerationNotices.suspended(userID, duration)])

        case .lifted(let userID, let entry):
            decide([.delete("suspensions/\(userID)")], entry, notices: [ModerationNotices.reinstated(userID)])
        }
    }

    /// Saves until when the account is suspended.
    private func suspension(of userID: String, _ duration: SuspensionDuration) -> CloudWrite {
        let until = store.account(id: userID)?.suspendedUntil
            ?? Calendar.current.date(byAdding: .day, value: duration.days, to: Date()) ?? Date()
        return .set("suspensions/\(userID)", ["until": until])
    }

    /// A decision and its history entry are saved together or not at all. People are told only when it was saved.
    private func decide(_ writes: [CloudWrite], _ entry: AuditEntry, notices: [ModerationNotices.Notice]) {
        guard var fields = CloudCoder.encode(entry) else { return }
        fields["adminID"] = uid
        context.send(writes + [.set("moderationAudit/\(entry.id)", fields)]) { [weak self] isSaved in
            guard isSaved, let self else { return }
            for (index, notice) in notices.enumerated() {
                context.notify(notice.memberID, id: "\(entry.id)-\(index)", kind: .accountNotice,
                               title: notice.title, body: notice.body, targetID: nil)
            }
        }
    }

    // MARK: Deleting the account

    /// Decisions about the person stay in the history. Their own reports go.
    func writesToDeleteEverything() async throws -> [CloudWrite] {
        guard context.role == .member else { return [] }
        return reportIDs.sorted().map { .delete("reports/\($0)") }
    }
}

/// Used when a report is sent or received.
private extension Report {
    /// Changes the ids between the app's own and the cloud's.
    func with(ids translate: (String) -> String) -> Report {
        var copy = self
        copy.reportedUserID = translate(reportedUserID)
        copy.reporterID = reporterID.map(translate)
        return copy
    }
}
