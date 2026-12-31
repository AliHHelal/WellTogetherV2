import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ CloudContext — who is signed in, and how ids are translated.             │
// │ SHARED (Sprint 5, Ali).                                                  │
// │                                                                          │
// │ Inside the app the signed-in person is always "me" (SocialStore.meID).   │
// │ In the database everyone has a Firebase user id. Translate only at the   │
// │ edge: `cloud(_:)` before writing, `local(_:)` after reading.             │
// └──────────────────────────────────────────────────────────────────────────┘

/// Shown by RootView: "You're offline" and "That change couldn't be saved".
@Observable
final class CloudStatus {
    var isOffline = false
    var problem: String?
}

/// A document that only holds a list of ids.
struct IDList: Codable, Equatable { var ids: [String] }

/// Shared by all cloud sync classes: who is signed in, and how to send, watch and notify.
final class CloudContext {
    static let me = "me"

    let database: CloudDatabase
    let uid: String
    let role: UserRole
    /// The name shown on things this person sends (feedback, decisions). Updated by the profile sync.
    var displayName: String
    let status: CloudStatus

    /// Everything that must arrive before the first screen is shown.
    private(set) var waitingFor: Set<String> = []
    var onReady: (() -> Void)?

    /// Remembers the signed-in user, the role and the database.
    init(database: CloudDatabase, uid: String, role: UserRole, displayName: String, status: CloudStatus) {
        self.database = database
        self.uid = uid
        self.role = role
        self.displayName = displayName
        self.status = status
    }

    // MARK: Ids

    func local(_ id: String) -> String { id == uid ? Self.me : id }
    func cloud(_ id: String) -> String { id == Self.me ? uid : id }

    /// "users/{uid}/workouts" for the signed-in person.
    func mine(_ collection: String) -> String { "users/\(uid)/\(collection)" }

    // MARK: Loading

    func wait(for name: String) { waitingFor.insert(name) }

    /// Marks one list as loaded. When the last one arrives, the app can open.
    func arrived(_ name: String) {
        guard waitingFor.remove(name) != nil, waitingFor.isEmpty else { return }
        onReady?()
    }

    // MARK: Watching shared data

    /// Listens to documents that several people change (posts, groups, challenges). `onChange` gets all of them each time.
    /// `retries`: access may start a moment after a write (a group just joined), so try again instead of showing an error.
    func watch<T: Decodable>(_ query: CloudQuery, as type: T.Type, required: Bool = true, retries: Int = 0,
                             onChange: @escaping ([(id: String, value: T)]) -> Void) -> CloudListener {
        let name = "\(query.path) \(query.filters)"
        if required { wait(for: name) }
        var hasAnswer = false
        return RetryingListener(retries: retries, start: { [weak self] fail in
            self?.database.listen(query, onChange: { snapshot in
                // An empty answer from the phone's cache only means "not known yet".
                if snapshot.isFromCache && snapshot.documents.isEmpty && !hasAnswer { return }
                hasAnswer = true
                onChange(snapshot.documents.compactMap { document in
                    CloudCoder.decode(T.self, from: document.data).map { (document.id, $0) }
                })
                self?.arrived(name)
            }, onError: fail)
        }, onFailure: { [weak self] error in
            if required { self?.report(error) }
            self?.arrived(name)
        })
    }

    // MARK: Writing

    /// Sends the writes. If the server refuses them, the listeners put the old values back and the member is told.
    /// `quietly` is for extras such as a notification to someone else: a failure is not worth a message.
    func send(_ writes: [CloudWrite], quietly: Bool = false, then: ((Bool) -> Void)? = nil) {
        guard !writes.isEmpty else { return }
        // One batch may hold 500 writes.
        for start in stride(from: 0, to: writes.count, by: 400) {
            let part = Array(writes[start..<min(start + 400, writes.count)])
            database.commit(part) { [weak self] error in
                if let error, !quietly { self?.report(error) }
                then?(error == nil)
            }
        }
    }

    func report(_ error: Error) {
        status.problem = Self.message(for: error)
    }

    /// Turns a Firestore error into a message the user understands.
    static func message(for error: Error) -> String {
        // Firestore error codes: 7 = permission denied, 8 = daily free limit reached, 14 = unavailable.
        switch (error as NSError).code {
        case 7: return "That change isn't allowed, so it was undone."
        case 8: return "The free daily limit was reached. Please try again tomorrow."
        case 14: return "No connection. Your change will be sent when you're back online."
        default: return "That change couldn't be saved. Please try again."
        }
    }

    // MARK: Telling someone else

    /// Puts a notification in another person's list. Sent once per `id`; a repeat is refused by the rules.
    func notify(_ memberID: String, id: String, kind: NotificationKind, title: String, body: String, targetID: String?) {
        let receiver = cloud(memberID)
        guard receiver != uid else { return }
        var fields: [String: Any] = [
            "kind": kind.rawValue, "title": String(title.prefix(100)), "body": String(body.prefix(300)),
            "id": id, "date": CloudValue.serverTime, "isRead": false, "fromUid": uid,
        ]
        if let targetID { fields["targetID"] = targetID }
        send([.set("users/\(receiver)/notifications/\(id)", fields)], quietly: true)
    }
}

/// Starts a listener again a few times before giving up. Firestore ends a listener after its first error.
private final class RetryingListener: CloudListener {
    private let start: (@escaping (Error) -> Void) -> CloudListener?
    private let onFailure: (Error) -> Void
    private var retries: Int
    private var listener: CloudListener?
    private var isStopped = false

    /// Starts listening straight away and remembers how many times it may try again.
    init(retries: Int, start: @escaping (@escaping (Error) -> Void) -> CloudListener?, onFailure: @escaping (Error) -> Void) {
        self.retries = retries
        self.start = start
        self.onFailure = onFailure
        begin()
    }

    /// Opens the listener, unless it was already stopped.
    private func begin() {
        guard !isStopped else { return }
        listener = start { [weak self] error in self?.failed(error) }
    }

    /// After an error, waits 2 seconds and tries again. Reports the error when no tries are left.
    private func failed(_ error: Error) {
        guard !isStopped else { return }
        listener?.stop()
        guard retries > 0 else { return onFailure(error) }
        retries -= 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in self?.begin() }
    }

    /// Stops listening for good.
    func stop() {
        isStopped = true
        listener?.stop()
    }
}
