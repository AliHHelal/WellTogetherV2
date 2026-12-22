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
// │ Data is saved to UserDefaults (demo mode). Firebase can later sit behind │
// │ the same methods — views and view models only ever call this API.        │
// └──────────────────────────────────────────────────────────────────────────┘

/// The measured activity of a challenge (the "Challenge type" field on Create Challenge).
enum ChallengeType: String, Codable, CaseIterable, Identifiable, Hashable {
    case steps = "Total steps"
    case workouts = "Workouts"
    case activeMinutes = "Active minutes"
    case water = "Water logged (ml)"
    case distance = "Distance (km)"

    var id: String { rawValue }

    var unit: String {
        switch self {
        case .steps: return "steps"
        case .workouts: return "workouts"
        case .activeMinutes: return "min"
        case .water: return "ml"
        case .distance: return "km"
        }
    }

    var symbol: String {
        switch self {
        case .steps: return "figure.walk"
        case .workouts: return "dumbbell.fill"
        case .activeMinutes: return "timer"
        case .water: return "drop.fill"
        case .distance: return "map.fill"
        }
    }

    var defaultTarget: Double {
        switch self {
        case .steps: return 70_000
        case .workouts: return 4
        case .activeMinutes: return 300
        case .water: return 14_000
        case .distance: return 25
        }
    }
}

enum ChallengeVisibility: String, Codable, CaseIterable, Identifiable, Hashable {
    case inviteOnly = "Invite only"
    case friendsOnly = "Friends"

    var id: String { rawValue }

    var explanation: String {
        switch self {
        case .inviteOnly: return "Only the friends you invite can see and join."
        case .friendsOnly: return "Your friends can see this challenge. They still need an invitation to join."
        }
    }
}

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

@Observable
final class ChallengeStore {
    static let meID = "me"

    private(set) var challenges: [Challenge]
    /// The challenge being set up between Create Challenge and Invite Friends (not saved until invites are sent).
    var draft: ChallengeDraft?

    private static let key = "challenges.v1"

    init() {
        if let saved = Persistence.load([Challenge].self, key: Self.key) {
            challenges = saved
        } else {
            challenges = ChallengeSeed.challenges()
            Persistence.save(challenges, key: Self.key)
        }
        completeFinishedChallenges()
    }

    // MARK: Lookups

    func challenge(id: String) -> Challenge? { challenges.first { $0.id == id } }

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
        for id in friendIDs where challenges[index].totals[id] == nil && !challenges[index].pendingInviteeIDs.contains(id) {
            challenges[index].pendingInviteeIDs.append(id)
        }
        persist()
    }

    // MARK: Invitations

    /// The member accepts: they join with a total of 0 and now appear on the leaderboard.
    func accept(_ challengeID: String, notifications: NotificationStore) {
        guard let index = challenges.firstIndex(where: { $0.id == challengeID }), challenges[index].status == .invited else { return }
        challenges[index].status = .active
        challenges[index].totals[Self.meID] = 0
        persist()
        notifications.add(AppNotification(
            kind: .challengeUpdate,
            title: "You joined \(challenges[index].name)",
            body: "Log your progress to climb the leaderboard.",
            targetID: challengeID))
    }

    func decline(_ challengeID: String) {
        guard let challenge = challenge(id: challengeID), challenge.status == .invited else { return }
        challenges.removeAll { $0.id == challengeID }
        persist()
    }

    /// Posts one notification per invitation the member has not been told about yet
    /// (NotificationStore ignores a repeat of the same title for the same challenge).
    func announceInvitations(to notifications: NotificationStore) {
        for challenge in challenges where challenge.status == .invited {
            notifications.add(AppNotification(
                kind: .challengeUpdate,
                title: "Challenge invitation",
                body: "\(host(of: challenge)) invited you to \(challenge.name).",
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

    private func persist() {
        Persistence.save(challenges, key: Self.key)
    }
}

// MARK: - Seed data

enum ChallengeSeed {
    /// Host names for the demo members (the real names come from SocialStore.directory in the views).
    static let hostNames: [String: String] = [
        "u-omar": "Omar Ali", "u-sara": "Sara Khalid", "u-noor": "Noor Hasan",
    ]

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
