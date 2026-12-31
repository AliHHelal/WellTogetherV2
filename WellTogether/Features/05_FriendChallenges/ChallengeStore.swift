import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ChallengeStore — friend challenges.                                      │
// │ OWNER: Hussain Ibrahim (Feature 5).                                      │
// │ Foundation written by Ali so notifications can link to a challenge.      │
// │                                                                          │
// │ RULES (design doc): friends must ACCEPT an invitation before they appear │
// │ on a leaderboard. Ranking: highest total first, ties share a rank.       │
// │                                                                          │
// │ Demo mode saves to UserDefaults. Online, every change is reported        │
// │ through `onCloud` and ChallengeCloudSync shows what the database has.    │
// │ Views and view models only ever call this API.                           │
// └──────────────────────────────────────────────────────────────────────────┘

/// The measured activity of a challenge (the "Challenge type" field on Create Challenge).
enum ChallengeType: String, Codable, CaseIterable, Identifiable, Hashable {
    case steps = "Total steps"
    case workouts = "Workouts"
    case activeMinutes = "Active minutes"
    case water = "Water logged (ml)"
    case distance = "Distance (km)"

    var id: String { rawValue }

    /// The unit shown after the number.
    var unit: String {
        switch self {
        case .steps: return "steps"
        case .workouts: return "workouts"
        case .activeMinutes: return "min"
        case .water: return "ml"
        case .distance: return "km"
        }
    }

    /// The icon of each type.
    var symbol: String {
        switch self {
        case .steps: return "figure.walk"
        case .workouts: return "dumbbell.fill"
        case .activeMinutes: return "timer"
        case .water: return "drop.fill"
        case .distance: return "map.fill"
        }
    }

    /// The target filled in when this type is chosen.
    var defaultTarget: Double {
        switch self {
        case .steps: return 70_000
        case .workouts: return 4
        case .activeMinutes: return 300
        case .water: return 14_000
        case .distance: return 25
        }
    }

    /// The smallest and largest total that make sense for a whole challenge.
    var targetRange: ClosedRange<Double> {
        switch self {
        case .steps: return 1_000...1_000_000
        case .workouts: return 1...100
        case .activeMinutes: return 10...20_000
        case .water: return 500...500_000
        case .distance: return 1...2_000
        }
    }

    /// Half a step or half a workout doesn't exist. Only distance can be "5.5".
    var usesWholeNumbers: Bool { self != .distance }
}

/// Who can find and join the challenge.
enum ChallengeVisibility: String, Codable, CaseIterable, Identifiable, Hashable {
    case inviteOnly = "Invite only"
    case friendsOnly = "Friends"
    case open = "Open"

    var id: String { rawValue }

    /// The explanation shown under each choice.
    var explanation: String {
        switch self {
        case .inviteOnly: return "Only the friends you invite can see and join."
        case .friendsOnly: return "Your friends can find this challenge and join it without an invitation."
        case .open: return "Any member can find this challenge and join it."
        }
    }
}

/// One challenge with its dates, target and everyone's totals.
struct Challenge: Identifiable, Codable, Hashable {
    enum Status: String, Codable, Hashable { case active, invited, completed }

    var id: String
    var name: String
    var typeName: String               // e.g. "Total steps"
    var targetPerParticipant: Double
    var startDate: Date
    var endDate: Date
    var hostID: String
    var status: Status
    /// Accepted participants only → member id : total so far.
    var totals: [String: Double]
    /// Unit shown next to numbers ("steps", "ml"…).
    var unit: String = ""
    var visibility: ChallengeVisibility = .inviteOnly
    /// Invited but NOT yet accepted. These people never appear in rankings.
    var pendingInviteeIDs: [String] = []
}

/// A form draft that travels from Create Challenge to Invite Friends.
struct ChallengeDraft: Hashable {
    var name: String
    var type: ChallengeType
    var targetPerParticipant: Double
    var startDate: Date
    var endDate: Date
    var visibility: ChallengeVisibility
}

/// One row of a leaderboard. Ties share a rank (1, 1, 3 …).
struct RankedEntry: Identifiable, Hashable {
    let memberID: String
    let total: Double
    let rank: Int
    var id: String { memberID }
}

/// What the signed-in member did. ChallengeCloudSync turns it into database writes.
enum ChallengeChange {
    case created(Challenge), updated(Challenge), cancelled(Challenge), finished(Challenge)
    case invited([String], to: Challenge)
    case joined(Challenge), declined(Challenge), left(Challenge)
    case progressed(Challenge)
}

/// Keeps the challenges and does all the calculations for them.
@Observable
final class ChallengeStore {
    static let meID = "me"

    /// Challenges the member hosts, joined, finished or is invited to.
    private(set) var challenges: [Challenge]
    /// Running challenges by other people that the member could join (Find Challenges). Not theirs yet.
    private(set) var joinable: [Challenge]
    /// The challenge being set up between Create Challenge and Invite Friends (not saved until invites are sent).
    var draft: ChallengeDraft?

    /// Online only. nil in demo mode.
    @ObservationIgnored var onCloud: ((ChallengeChange) -> Void)?

    private static let key = "challenges.v1"
    private static let joinableKey = "challenges.joinable"

    /// Online the lists start empty and Firestore fills them. Demo mode uses sample challenges.
    init() {
        guard Persistence.usesDemoData else {
            joinable = []
            challenges = []
            return
        }
        joinable = Persistence.load([Challenge].self, key: Self.joinableKey) ?? ChallengeSeed.joinable()
        if let saved = Persistence.load([Challenge].self, key: Self.key) {
            challenges = saved
        } else {
            challenges = ChallengeSeed.challenges()
            Persistence.save(challenges, key: Self.key)
        }
        completeFinishedChallenges()
    }

    /// Shows what the database has. Never sent back.
    func apply(challenges mine: [Challenge], joinable others: [Challenge]) {
        challenges = mine
        joinable = others
    }

    // MARK: Lookups

    func challenge(id: String) -> Challenge? {
        challenges.first { $0.id == id } ?? joinable.first { $0.id == id }
    }

    /// What Find Challenges lists: open to everyone, or a friend's challenge shared with friends. Ending soonest first.
    func joinableChallenges(friendIDs: Set<String>) -> [Challenge] {
        joinable.filter { challenge in
            challenge.endDate.startOfDay >= Date().startOfDay
                && (challenge.visibility == .open || (challenge.visibility == .friendsOnly && friendIDs.contains(challenge.hostID)))
        }
        .sorted { $0.endDate < $1.endDate }
    }

    func isJoinable(_ challengeID: String) -> Bool { joinable.contains { $0.id == challengeID } }

    /// The target can only change while nobody has logged progress, so everyone competes on the same terms.
    func canChangeTarget(of challenge: Challenge) -> Bool { challenge.totals.values.allSatisfy { $0 == 0 } }

    func challenges(with status: Challenge.Status) -> [Challenge] {
        challenges.filter { $0.status == status }.sorted { $0.endDate > $1.endDate }
    }

    var activeCount: Int { challenges.filter { $0.status == .active }.count }
    var invitedCount: Int { challenges.filter { $0.status == .invited }.count }

    /// Accepted participants, best first. Highest total ranks first and ties share a rank.
    func ranking(of challengeID: String) -> [RankedEntry] {
        guard let challenge = challenge(id: challengeID) else { return [] }
        let sorted = challenge.totals.sorted { lhs, rhs in
            lhs.value == rhs.value ? lhs.key < rhs.key : lhs.value > rhs.value
        }
        var result: [RankedEntry] = []
        for (index, item) in sorted.enumerated() {
            let rank: Int
            if let previous = result.last, previous.total == item.value {
                rank = previous.rank
            } else {
                rank = index + 1
            }
            result.append(RankedEntry(memberID: item.key, total: item.value, rank: rank))
        }
        return result
    }

    func myRank(in challengeID: String) -> Int? {
        ranking(of: challengeID).first { $0.memberID == Self.meID }?.rank
    }

    func isParticipant(_ memberID: String = ChallengeStore.meID, in challengeID: String) -> Bool {
        challenge(id: challengeID)?.totals[memberID] != nil
    }

    func myTotal(in challengeID: String) -> Double {
        challenge(id: challengeID)?.totals[Self.meID] ?? 0
    }

    /// How many accepted participants have reached the target.
    func participantsWhoReachedTarget(_ challengeID: String) -> Int {
        guard let challenge = challenge(id: challengeID) else { return 0 }
        return challenge.totals.values.filter { $0 >= challenge.targetPerParticipant }.count
    }

    // MARK: Results (used by badges)

    /// Completed challenges the member took part in.
    var finishedCount: Int {
        challenges.filter { $0.status == .completed && $0.totals[Self.meID] != nil }.count
    }

    /// Completed challenges the member won against at least one other person. A shared first place counts;
    /// a total of 0 never does.
    var wonCount: Int {
        challenges.filter {
            $0.status == .completed && $0.totals.count > 1 && myTotal(in: $0.id) > 0 && myRank(in: $0.id) == 1
        }.count
    }

    // MARK: Dates

    /// The number of days, with the first and last day included.
    func totalDays(of challenge: Challenge) -> Int {
        let days = Calendar.current.dateComponents([.day], from: challenge.startDate.startOfDay, to: challenge.endDate.startOfDay).day ?? 0
        return max(1, days + 1)
    }

    /// 1-based day of the challenge today, clamped to 0 (not started) … totalDays.
    func dayNumber(of challenge: Challenge) -> Int {
        let days = Calendar.current.dateComponents([.day], from: challenge.startDate.startOfDay, to: Date().startOfDay).day ?? 0
        if days < 0 { return 0 }
        return min(days + 1, totalDays(of: challenge))
    }

    /// "Day 4 of 7", "Starts 1 Dec", "Ended 14 Nov".
    func dayText(of challenge: Challenge) -> String {
        if challenge.status == .completed { return "Ended \(challenge.endDate.dayMonth)" }
        let day = dayNumber(of: challenge)
        if day == 0 { return "Starts \(challenge.startDate.dayMonth)" }
        return "Day \(day) of \(totalDays(of: challenge))"
    }

    // MARK: Create / invite

    /// Publishes the draft with the host (the signed-in member) as the first accepted participant.
    @discardableResult
    func createChallenge(from draft: ChallengeDraft, inviting friendIDs: [String], notifications: NotificationStore) -> Challenge {
        let challenge = Challenge(
            id: "ch-" + UUID().uuidString.prefix(8).lowercased(),
            name: draft.name,
            typeName: draft.type.rawValue,
            targetPerParticipant: draft.targetPerParticipant,
            startDate: draft.startDate.startOfDay,
            endDate: draft.endDate.startOfDay,
            hostID: Self.meID,
            status: .active,
            totals: [Self.meID: 0],
            unit: draft.type.unit,
            visibility: draft.visibility,
            pendingInviteeIDs: Array(Set(friendIDs)).sorted()
        )
        challenges.append(challenge)
        self.draft = nil
        persist()
        onCloud?(.created(challenge))
        if !challenge.pendingInviteeIDs.isEmpty {
            notifications.add(AppNotification(
                kind: .challengeUpdate,
                title: "Invitations sent",
                body: "\(challenge.pendingInviteeIDs.count) friend\(challenge.pendingInviteeIDs.count == 1 ? "" : "s") invited to \(challenge.name). They appear once they accept.",
                targetID: challenge.id))
        }
        return challenge
    }

    /// Reopens the picker for an existing challenge. Already-invited and already-joined friends are skipped.
    func invite(_ friendIDs: [String], to challengeID: String) {
        guard let index = challenges.firstIndex(where: { $0.id == challengeID }) else { return }
        let new = friendIDs.filter { challenges[index].totals[$0] == nil && !challenges[index].pendingInviteeIDs.contains($0) }
        guard !new.isEmpty else { return }
        challenges[index].pendingInviteeIDs += new
        persist()
        onCloud?(.invited(new, to: challenges[index]))
    }

    // MARK: Invitations

    /// The member accepts: they join with a total of 0 and now appear on the leaderboard.
    func accept(_ challengeID: String, notifications: NotificationStore) {
        guard let index = challenges.firstIndex(where: { $0.id == challengeID }), challenges[index].status == .invited else { return }
        challenges[index].status = .active
        challenges[index].totals[Self.meID] = 0
        challenges[index].pendingInviteeIDs.removeAll { $0 == Self.meID }
        persist()
        onCloud?(.joined(challenges[index]))
        notifications.add(AppNotification(
            kind: .challengeUpdate,
            title: "You joined \(challenges[index].name)",
            body: "Log your progress to climb the leaderboard.",
            targetID: challengeID))
    }

    /// Refuses an invitation and removes the challenge from the list.
    func decline(_ challengeID: String) {
        guard let challenge = challenge(id: challengeID), challenge.status == .invited else { return }
        challenges.removeAll { $0.id == challengeID }
        persist()
        onCloud?(.declined(challenge))
    }

    /// Posts one notification per invitation the member has not been told about yet
    /// (NotificationStore ignores a repeat of the same title for the same challenge).
    func announceInvitations(to notifications: NotificationStore, isBlocked: (String) -> Bool = { _ in false }) {
        guard onCloud == nil else { return }   // online, the person who invites sends the notification
        for challenge in challenges where challenge.status == .invited && !isBlocked(challenge.hostID) {
            notifications.add(AppNotification(
                kind: .challengeUpdate,
                title: "Challenge invitation",
                body: "\(host(of: challenge)) invited you to \(challenge.name).",
                targetID: challenge.id))
        }
    }

    // MARK: Join / leave

    /// Joins an open challenge with a total of 0.
    @discardableResult
    func join(_ challengeID: String, notifications: NotificationStore) -> Bool {
        guard let index = joinable.firstIndex(where: { $0.id == challengeID }),
              joinable[index].endDate.startOfDay >= Date().startOfDay else { return false }
        var challenge = joinable.remove(at: index)
        challenge.status = .active
        challenge.totals[Self.meID] = 0
        challenges.append(challenge)
        persist()
        onCloud?(.joined(challenge))
        notifications.add(AppNotification(
            kind: .challengeUpdate,
            title: "You joined \(challenge.name)",
            body: "Log your progress to climb the leaderboard.",
            targetID: challenge.id))
        return true
    }

    /// Leaves an active challenge. The member's total is removed from the leaderboard. Hosts cancel instead.
    @discardableResult
    func leave(_ challengeID: String) -> Bool {
        guard let index = challenges.firstIndex(where: { $0.id == challengeID }),
              challenges[index].status == .active, challenges[index].hostID != Self.meID,
              challenges[index].totals[Self.meID] != nil else { return false }
        var challenge = challenges.remove(at: index)
        challenge.totals[Self.meID] = nil
        if challenge.visibility != .inviteOnly { joinable.append(challenge) }   // can be joined again
        persist()
        onCloud?(.left(challenge))
        return true
    }

    // MARK: Host: edit / cancel

    /// Changes one of my active challenges. The type and target are kept once anyone has logged progress,
    /// and the start date is kept once the challenge has started.
    @discardableResult
    func update(_ challengeID: String, with draft: ChallengeDraft) -> Bool {
        guard let index = challenges.firstIndex(where: { $0.id == challengeID }),
              challenges[index].hostID == Self.meID, challenges[index].status == .active,
              draft.endDate.startOfDay >= Date().startOfDay else { return false }
        challenges[index].name = draft.name
        challenges[index].visibility = draft.visibility
        challenges[index].endDate = draft.endDate.startOfDay
        if challenges[index].startDate.startOfDay > Date().startOfDay {
            challenges[index].startDate = draft.startDate.startOfDay
        }
        if canChangeTarget(of: challenges[index]) {
            challenges[index].typeName = draft.type.rawValue
            challenges[index].unit = draft.type.unit
            challenges[index].targetPerParticipant = draft.targetPerParticipant
        }
        persist()
        onCloud?(.updated(challenges[index]))
        return true
    }

    /// Deletes one of my active challenges for everyone. No results are kept and no badge is earned.
    @discardableResult
    func cancel(_ challengeID: String) -> Bool {
        guard let challenge = challenges.first(where: { $0.id == challengeID }),
              challenge.hostID == Self.meID, challenge.status == .active else { return false }
        challenges.removeAll { $0.id == challengeID }
        persist()
        onCloud?(.cancelled(challenge))
        return true
    }

    // MARK: Reminders

    /// One reminder on the day before a challenge ends and one on its last day.
    func announceDeadlines(to notifications: NotificationStore) {
        for challenge in challenges where challenge.status == .active && challenge.totals[Self.meID] != nil {
            let days = Calendar.current.dateComponents([.day], from: Date().startOfDay, to: challenge.endDate.startOfDay).day ?? 99
            guard days == 0 || days == 1 else { continue }
            notifications.add(AppNotification(
                kind: .challengeUpdate,
                title: days == 0 ? "\(challenge.name) ends today" : "\(challenge.name) ends tomorrow",
                body: "Add your last progress before the standings are final.",
                targetID: challenge.id))
        }
    }

    // MARK: Progress

    /// Adds to the member's total. Posts a notification if their rank improved.
    func addProgress(_ amount: Double, to challengeID: String, notifications: NotificationStore) {
        guard amount > 0, let index = challenges.firstIndex(where: { $0.id == challengeID }),
              challenges[index].status == .active, challenges[index].totals[Self.meID] != nil else { return }
        let before = myRank(in: challengeID)
        challenges[index].totals[Self.meID, default: 0] += amount
        persist()
        onCloud?(.progressed(challenges[index]))
        if let before, let after = myRank(in: challengeID), after < before {
            notifications.add(AppNotification(
                kind: .challengeUpdate,
                title: "Challenge update",
                body: "You moved up to \(Self.ordinal(after)) place in the \(challenges[index].name).",
                targetID: challengeID))
        }
    }

    /// Ends a challenge now (host only) and tells the member their final place.
    func finish(_ challengeID: String, notifications: NotificationStore) {
        guard let index = challenges.firstIndex(where: { $0.id == challengeID }), challenges[index].status == .active else { return }
        challenges[index].status = .completed
        challenges[index].pendingInviteeIDs = []
        if challenges[index].endDate.startOfDay > Date().startOfDay {
            challenges[index].endDate = Date().startOfDay
        }
        persist()
        onCloud?(.finished(challenges[index]))
        if let rank = myRank(in: challengeID) {
            notifications.add(AppNotification(
                kind: .challengeUpdate,
                title: "Challenge finished",
                body: "\(challenges[index].name) is over. You finished \(Self.ordinal(rank)).",
                targetID: challengeID))
        }
    }

    /// Active challenges whose end date has passed become completed.
    func completeFinishedChallenges() {
        var changed = false
        for index in challenges.indices where challenges[index].status == .active
            && challenges[index].endDate.startOfDay < Date().startOfDay {
            challenges[index].status = .completed
            challenges[index].pendingInviteeIDs = []
            changed = true
        }
        if changed { persist() }
    }

    // MARK: Helpers

    func host(of challenge: Challenge) -> String {
        challenge.hostID == Self.meID ? "You" : ChallengeSeed.hostNames[challenge.hostID] ?? "A friend"
    }

    /// Writes a place as 1st, 2nd, 3rd and so on.
    static func ordinal(_ n: Int) -> String {
        let suffix: String
        switch (n % 100, n % 10) {
        case (11...13, _): suffix = "th"
        case (_, 1): suffix = "st"
        case (_, 2): suffix = "nd"
        case (_, 3): suffix = "rd"
        default: suffix = "th"
        }
        return "\(n)\(suffix)"
    }

    /// Saves the challenges on the device.
    private func persist() {
        Persistence.save(challenges, key: Self.key)
        Persistence.save(joinable, key: Self.joinableKey)
    }
}

// MARK: - Seed data

/// Sample challenges for demo mode.
enum ChallengeSeed {
    /// Host names for the demo members (the real names come from SocialStore.directory in the views).
    static let hostNames: [String: String] = [
        "u-omar": "Omar Ali", "u-sara": "Sara Khalid", "u-noor": "Noor Hasan",
    ]

    /// Demo challenges by other people, for Find Challenges.
    static func joinable() -> [Challenge] {
        let now = Date()
        return [
            Challenge(id: "ch-7", name: "Move Every Day", typeName: ChallengeType.activeMinutes.rawValue, targetPerParticipant: 420,
                      startDate: now.daysAgo(2), endDate: now.daysAgo(-11), hostID: "u-mariam", status: .active,
                      totals: ["u-mariam": 55, "u-yousif": 40, "u-khalil": 20], unit: "min", visibility: .open),
            Challenge(id: "ch-8", name: "100 km Month", typeName: ChallengeType.distance.rawValue, targetPerParticipant: 100,
                      startDate: now.daysAgo(5), endDate: now.daysAgo(-24), hostID: "u-yousif", status: .active,
                      totals: ["u-yousif": 18, "u-mariam": 12], unit: "km", visibility: .open),
            Challenge(id: "ch-9", name: "Three Workouts Together", typeName: ChallengeType.workouts.rawValue, targetPerParticipant: 3,
                      startDate: now.daysAgo(0), endDate: now.daysAgo(-6), hostID: "u-sara", status: .active,
                      totals: ["u-sara": 0, "u-omar": 0], unit: "workouts", visibility: .friendsOnly),
        ]
    }

    /// The member's own sample challenges.
    static func challenges() -> [Challenge] {
        let now = Date()
        return [
            Challenge(id: "ch-1", name: "7-Day Step Challenge", typeName: ChallengeType.steps.rawValue, targetPerParticipant: 70_000,
                      startDate: now.daysAgo(3), endDate: now.daysAgo(-3), hostID: "u-omar", status: .active,
                      totals: ["me": 31_200, "u-omar": 34_800, "u-sara": 29_500], unit: "steps",
                      visibility: .inviteOnly, pendingInviteeIDs: ["u-noor"]),
            Challenge(id: "ch-4", name: "Workout Streak Week", typeName: ChallengeType.workouts.rawValue, targetPerParticipant: 5,
                      startDate: now.daysAgo(2), endDate: now.daysAgo(-4), hostID: "me", status: .active,
                      totals: ["me": 2, "u-noor": 2, "u-sara": 1], unit: "workouts",
                      visibility: .friendsOnly),
            Challenge(id: "ch-2", name: "Hydration Week", typeName: ChallengeType.water.rawValue, targetPerParticipant: 14_000,
                      startDate: now.daysAgo(-1), endDate: now.daysAgo(-8), hostID: "u-noor", status: .invited,
                      totals: ["u-noor": 0], unit: "ml", visibility: .inviteOnly),
            Challenge(id: "ch-5", name: "Weekend Walk-a-thon", typeName: ChallengeType.distance.rawValue, targetPerParticipant: 20,
                      startDate: now.daysAgo(-2), endDate: now.daysAgo(-5), hostID: "u-sara", status: .invited,
                      totals: ["u-sara": 0], unit: "km", visibility: .friendsOnly),
            Challenge(id: "ch-3", name: "Weekend Warriors", typeName: ChallengeType.workouts.rawValue, targetPerParticipant: 4,
                      startDate: now.daysAgo(21), endDate: now.daysAgo(14), hostID: "u-sara", status: .completed,
                      totals: ["me": 4, "u-sara": 5, "u-omar": 3], unit: "workouts", visibility: .inviteOnly),
            Challenge(id: "ch-6", name: "Active Minutes Sprint", typeName: ChallengeType.activeMinutes.rawValue, targetPerParticipant: 300,
                      startDate: now.daysAgo(40), endDate: now.daysAgo(33), hostID: "me", status: .completed,
                      totals: ["me": 260, "u-omar": 310, "u-noor": 260, "u-sara": 120], unit: "min", visibility: .friendsOnly),
        ]
    }
}
