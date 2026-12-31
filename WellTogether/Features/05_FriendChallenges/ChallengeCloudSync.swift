import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ChallengeCloudSync — challenges and earned badges, online.               │
// │ OWNER: Hussain Ibrahim (Challenges & Badges)                             │
// │                                                                          │
// │  challenges/{id}           one document shared by everyone in it         │
// │  users/{uid}/badges/{id}   when I earned a badge (never changed again)   │
// │                                                                          │
// │ "Invited", "active" and "completed" are not saved: they follow from who  │
// │ is looking and from the end date, so nothing has to run at midnight.     │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the challenges the same for everyone who takes part.
final class ChallengeCloudSync: FeatureSync {
    /// One challenge the way it is saved in Firestore.
    struct ChallengeDocument: Codable {
        var name: String
        var typeName: String
        var targetPerParticipant: Double
        var startDate: Date
        var endDate: Date
        var hostID: String
        /// The host ended it early.
        var isFinished: Bool
        var totals: [String: Double]
        var unit: String
        var visibility: ChallengeVisibility
        /// The keys of `totals`, because a search can't look at the keys of a map.
        var participantIDs: [String]
        var pendingInviteeIDs: [String]
        /// The host's friends for a "Friends" challenge, otherwise empty.
        var visibleTo: [String]
    }

    struct EarnedBadge: Codable, Equatable { var earnedAt: Date }

    private let env: AppEnvironment
    private let context: CloudContext
    private var uid: String { context.uid }

    private var listeners: [CloudListener] = []
    private var found: [String: [String: ChallengeDocument]] = [:]
    private var friends: Set<String> = []
    private let badges: SyncedCollection<EarnedBadge>

    /// Prepares the badge list. The challenge lists are opened in start().
    init(env: AppEnvironment, context: CloudContext) {
        self.env = env
        self.context = context
        badges = SyncedCollection(context.mine("badges"), context: context)
    }

    /// Listens to my challenges, my invitations and the ones I can join.
    func start() {
        guard context.role == .member else { return }
        watch("mine", .arrayContains("participantIDs", uid))
        watch("invited", .arrayContains("pendingInviteeIDs", uid))
        watch("friends", .arrayContains("visibleTo", uid))
        watch("open", .equal("visibility", ChallengeVisibility.open.rawValue))

        let friendships = CloudQuery(path: "friendships", filters: [.arrayContains("members", uid)])
        listeners.append(context.watch(friendships, as: CommunityCloudSync.FriendshipDocument.self) { [weak self] documents in
            guard let self else { return }
            friends = Set(documents.flatMap(\.value.members)).subtracting([uid])
            shareWithFriends()
        })

        badges.start { [weak self] in self?.env.achievements.apply($0.mapValues(\.earnedAt)) }
        env.achievements.onChange = { [weak self] in
            guard let self else { return }
            badges.push(env.achievements.earnedDates.mapValues { EarnedBadge(earnedAt: $0) })
        }
        env.challenges.onCloud = { [weak self] in self?.send($0) }
    }

    /// Stops listening for changes.
    func stop() {
        listeners.forEach { $0.stop() }
        listeners = []
        badges.stop()
        env.challenges.onCloud = nil
    }

    // MARK: Showing

    /// Opens one of the challenge lists and shows it again after every change.
    private func watch(_ name: String, _ filter: CloudQuery.Filter) {
        let query = CloudQuery(path: "challenges", filters: [filter])
        listeners.append(context.watch(query, as: ChallengeDocument.self) { [weak self] documents in
            guard let self else { return }
            found[name] = Dictionary(documents.map { ($0.id, $0.value) }, uniquingKeysWith: { _, last in last })
            show()
            if name == "mine" { shareWithFriends() }
        })
    }

    private var all: [String: ChallengeDocument] {
        found.values.reduce(into: [:]) { result, part in result.merge(part) { _, new in new } }
    }

    /// Splits the challenges into mine and the ones I can join.
    private func show() {
        var mine: [Challenge] = []
        var joinable: [Challenge] = []
        for (id, document) in all {
            let challenge = challenge(id: id, document)
            if document.participantIDs.contains(uid) || challenge.status == .invited {
                mine.append(challenge)
            } else if challenge.status == .active {
                joinable.append(challenge)
            }
        }
        env.challenges.apply(challenges: mine, joinable: joinable)
        env.challenges.announceDeadlines(to: env.notifications)
        env.refreshBadges()
    }

    /// Turns the Firestore document into the app's own Challenge.
    private func challenge(id: String, _ document: ChallengeDocument) -> Challenge {
        let isOver = document.isFinished || document.endDate.startOfDay < Date().startOfDay
        let status: Challenge.Status = isOver ? .completed : document.pendingInviteeIDs.contains(uid) ? .invited : .active
        return Challenge(id: id, name: document.name, typeName: document.typeName,
                         targetPerParticipant: document.targetPerParticipant,
                         startDate: document.startDate, endDate: document.endDate,
                         hostID: context.local(document.hostID), status: status,
                         totals: Dictionary(document.totals.map { (context.local($0), $1) }, uniquingKeysWith: { _, last in last }),
                         unit: document.unit, visibility: document.visibility,
                         pendingInviteeIDs: isOver ? [] : document.pendingInviteeIDs.map(context.local))
    }

    /// A "Friends" challenge I host can be found by the friends I have now.
    private func shareWithFriends() {
        guard found["mine"] != nil else { return }
        let wanted = friends.sorted()
        let outdated = all.filter { $0.value.hostID == uid && $0.value.visibility == .friendsOnly && $0.value.visibleTo != wanted }
        context.send(outdated.keys.sorted().map { .update("challenges/\($0)", ["visibleTo": wanted]) }, quietly: true)
    }

    // MARK: Sending what the member did

    /// Sends one change to Firestore and notifies the people it concerns.
    private func send(_ change: ChallengeChange) {
        let myName = context.displayName
        func path(_ challenge: Challenge) -> String { "challenges/\(challenge.id)" }
        func audience(_ challenge: Challenge) -> [String] { challenge.visibility == .friendsOnly ? friends.sorted() : [] }

        switch change {
        case .created(let challenge):
            let document = ChallengeDocument(
                name: challenge.name, typeName: challenge.typeName, targetPerParticipant: challenge.targetPerParticipant,
                startDate: challenge.startDate, endDate: challenge.endDate, hostID: uid, isFinished: false,
                totals: [uid: 0], unit: challenge.unit, visibility: challenge.visibility, participantIDs: [uid],
                pendingInviteeIDs: challenge.pendingInviteeIDs, visibleTo: audience(challenge))
            guard let fields = CloudCoder.encode(document) else { return }
            context.send([.set(path(challenge), fields)])
            tellInvited(challenge.pendingInviteeIDs, about: challenge)

        case .updated(let challenge):
            context.send([.update(path(challenge), [
                "name": challenge.name, "typeName": challenge.typeName, "unit": challenge.unit,
                "targetPerParticipant": challenge.targetPerParticipant,
                "startDate": challenge.startDate, "endDate": challenge.endDate,
                "visibility": challenge.visibility.rawValue, "visibleTo": audience(challenge),
            ])])

        case .cancelled(let challenge):
            context.send([.delete(path(challenge))])
            tellOthers(in: challenge, id: "cancelled", title: "Challenge cancelled", body: "\(myName) cancelled \(challenge.name).")

        case .finished(let challenge):
            context.send([.update(path(challenge), [
                "isFinished": true, "endDate": challenge.endDate, "pendingInviteeIDs": [String](),
            ])])
            tellOthers(in: challenge, id: "finished", title: "Challenge finished", body: "\(challenge.name) is over. See the final standings.")

        case .invited(let people, let challenge):
            context.send([.update(path(challenge), ["pendingInviteeIDs": CloudValue.addToArray(people)])])
            tellInvited(people, about: challenge)

        case .joined(let challenge):
            context.send([.update(path(challenge), [
                "participantIDs": CloudValue.addToArray([uid]), "pendingInviteeIDs": CloudValue.removeFromArray([uid]),
                "totals.\(uid)": 0,
            ])])
            context.notify(challenge.hostID, id: "joined-\(challenge.id)-\(uid)", kind: .challengeUpdate,
                           title: "\(myName) joined \(challenge.name)", body: "Check the leaderboard.", targetID: challenge.id)

        case .declined(let challenge):
            context.send([.update(path(challenge), ["pendingInviteeIDs": CloudValue.removeFromArray([uid])])])

        case .left(let challenge):
            context.send([.update(path(challenge), Self.leaving(uid))])

        case .progressed(let challenge):
            context.send([.update(path(challenge), ["totals.\(uid)": challenge.totals[ChallengeStore.meID] ?? 0])])
        }
    }

    private static func leaving(_ uid: String) -> [String: Any] {
        ["participantIDs": CloudValue.removeFromArray([uid]), "totals.\(uid)": CloudValue.deleteField]
    }

    /// Notifies each invited friend.
    private func tellInvited(_ people: [String], about challenge: Challenge) {
        for person in people {
            context.notify(person, id: "invite-\(challenge.id)", kind: .challengeUpdate, title: "Challenge invitation",
                           body: "\(context.displayName) invited you to \(challenge.name).", targetID: challenge.id)
        }
    }

    /// Notifies the other people in the challenge.
    private func tellOthers(in challenge: Challenge, id: String, title: String, body: String) {
        for person in challenge.totals.keys where person != ChallengeStore.meID {
            context.notify(person, id: "\(id)-\(challenge.id)", kind: .challengeUpdate, title: title, body: body, targetID: challenge.id)
        }
    }

    // MARK: Deleting the account

    /// Everything to remove when the member deletes the account.
    func writesToDeleteEverything() async throws -> [CloudWrite] {
        guard context.role == .member else { return [] }
        var writes = try await context.deletesForMine(["badges"])
        for (id, document) in all.sorted(by: { $0.key < $1.key }) {
            if document.hostID == uid {
                writes.append(.delete("challenges/\(id)"))
            } else if document.participantIDs.contains(uid) {
                writes.append(.update("challenges/\(id)", Self.leaving(uid)))
            } else if document.pendingInviteeIDs.contains(uid) {
                writes.append(.update("challenges/\(id)", ["pendingInviteeIDs": CloudValue.removeFromArray([uid])]))
            }
        }
        return writes
    }
}
