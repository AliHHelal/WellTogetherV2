import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Friend Challenges.  OWNER: Hussain Ibrahim (Feature 5)   │
// │                                                                          │
// │ MVVM split (same as Wellness Goals):                                     │
// │   View       — layout only, binds to the view model's fields             │
// │   ViewModel  — form state, validation, "build the thing to save"         │
// │   Store      — ChallengeStore keeps the data and its rules               │
// │ The store is passed into each method (`vm.save(into: store)`), so a view │
// │ model has no globals and can be tested with a plain `ChallengeStore()`.  │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Shared formatting

/// The challenge's amounts, icon and dates, ready to show on screen.
extension Challenge {
    /// "31,200 steps"
    func amountText(_ value: Double) -> String {
        let number = Format.number(value, decimals: 1)
        return unit.isEmpty ? number : "\(number) \(unit)"
    }

    var targetText: String { amountText(targetPerParticipant) }

    var type: ChallengeType? { ChallengeType(rawValue: typeName) }

    var symbol: String { type?.symbol ?? "trophy.fill" }

    var dateRangeText: String { "\(startDate.dayMonth) – \(endDate.dayMonth)" }
}

/// Turns challenge numbers into text and checks the typed ones.
enum ChallengeFormat {
    /// A number for a text field, with no thousands separator ("70000"). "70,000" would be read back as 70.
    static func field(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }

    /// What is wrong with a typed amount, or nil. "70,000" would be read as 70, so it is refused.
    static func numberProblem(_ text: String, type: ChallengeType?, example: Double) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        if trimmed.range(of: "^[0-9]{1,3}(,[0-9]{3})+$", options: .regularExpression) != nil {
            return "Write the number without commas, for example \(field(example))."
        }
        guard let value = Format.parse(trimmed), value.isFinite else { return "Enter a number, for example \(field(example))." }
        if value <= 0 { return "Enter a number greater than 0." }
        if type?.usesWholeNumbers == true && value != value.rounded() { return "Enter a whole number." }
        return nil
    }
}

/// The person's name, or "You" for the member.
enum ChallengeNames {
    /// "You" for the signed-in member, otherwise the name from the people directory.
    static func display(_ memberID: String, social: SocialStore) -> String {
        memberID == ChallengeStore.meID ? "You" : social.name(of: memberID)
    }
}

// MARK: - Create Challenge

/// The form for creating or editing a challenge.
@MainActor
@Observable
final class CreateChallengeViewModel {
    var name = ""
    private(set) var type: ChallengeType = .steps
    var targetText = ChallengeFormat.field(ChallengeType.steps.defaultTarget)
    var startDate = Date().startOfDay
    var endDate = Date().startOfDay.daysAgo(-6)
    var visibility: ChallengeVisibility = .inviteOnly
    private(set) var showErrors = false
    private var loaded = false
    /// False when others already logged progress on the challenge being edited.
    private(set) var canChangeTarget = true
    /// False when the challenge being edited has started.
    private(set) var canChangeStart = true

    static let maxNameLength = 40
    static let minNameLength = 3
    static let maxDays = 90
    /// Names of my other active challenges, in lower case.
    private var takenNames: Set<String> = []

    /// The names of my other active challenges, so a name is not used twice.
    private func loadTakenNames(from store: ChallengeStore, except challengeID: String? = nil) {
        takenNames = Set(store.challenges
            .filter { $0.hostID == ChallengeStore.meID && $0.status == .active && $0.id != challengeID }
            .map { $0.name.lowercased() })
    }

    /// Changes the type and fills in its usual target.
    func setType(_ new: ChallengeType) {
        guard new != type else { return }
        type = new
        targetText = ChallengeFormat.field(new.defaultTarget)
    }

    /// Restores the form when the member comes back from Invite Friends with the draft still saved.
    func load(from store: ChallengeStore) {
        loadTakenNames(from: store)
        guard !loaded else { return }
        loaded = true
        guard let draft = store.draft else { return }
        name = draft.name
        type = draft.type
        targetText = ChallengeFormat.field(draft.targetPerParticipant)
        startDate = draft.startDate
        endDate = draft.endDate
        visibility = draft.visibility
    }

    /// Fills the form from one of my active challenges. Returns false when it can't be edited.
    func load(editing challengeID: String, from store: ChallengeStore) -> Bool {
        guard !loaded else { return true }
        guard let challenge = store.challenge(id: challengeID), challenge.hostID == ChallengeStore.meID,
              challenge.status == .active else { return false }
        loaded = true
        loadTakenNames(from: store, except: challengeID)
        name = challenge.name
        type = challenge.type ?? .steps
        targetText = ChallengeFormat.field(challenge.targetPerParticipant)
        startDate = challenge.startDate
        endDate = challenge.endDate
        visibility = challenge.visibility
        canChangeTarget = store.canChangeTarget(of: challenge)
        canChangeStart = challenge.startDate.startOfDay > Date().startOfDay
        return true
    }

    /// Validates and saves an edited challenge.
    func saveEdit(of challengeID: String, into store: ChallengeStore) -> Bool {
        showErrors = true
        guard isValid, let draft = makeDraft() else { return false }
        return store.update(challengeID, with: draft)
    }

    // MARK: Validation
    // Each check returns the problem in plain words, or nil. The form shows it after the first try.

    var nameError: String? { showErrors ? nameProblem : nil }
    var targetError: String? { showErrors ? targetProblem : nil }
    var dateError: String? { showErrors ? dateProblem : nil }

    var isValid: Bool { nameProblem == nil && targetProblem == nil && dateProblem == nil }

    /// What is wrong with the name, or nil when it is fine.
    private var nameProblem: String? {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Give your challenge a name." }
        if trimmed.count < Self.minNameLength { return "Use at least \(Self.minNameLength) characters." }
        if trimmed.count > Self.maxNameLength { return "Use \(Self.maxNameLength) characters or fewer." }
        if !trimmed.contains(where: \.isLetter) { return "Use at least one letter in the name." }
        if !TextFilter.isClean(trimmed) { return TextFilter.message }
        if takenNames.contains(trimmed.lowercased()) { return "You already have an active challenge with this name." }
        return nil
    }

    /// What is wrong with the target, or nil when it is fine.
    private var targetProblem: String? {
        guard canChangeTarget else { return nil }   // it stays the same
        if let problem = ChallengeFormat.numberProblem(targetText, type: type, example: type.defaultTarget) { return problem }
        guard let value = Format.parse(targetText) else { return nil }
        let range = type.targetRange
        if value < range.lowerBound { return "The target must be at least \(Format.number(range.lowerBound)) \(type.unit)." }
        if value > range.upperBound { return "The target can be up to \(Format.number(range.upperBound)) \(type.unit)." }
        return nil
    }

    /// What is wrong with the dates, or nil when they are fine.
    private var dateProblem: String? {
        let start = startDate.startOfDay, end = endDate.startOfDay, today = Date().startOfDay
        if canChangeStart && start < today { return "The start date can't be in the past." }
        if end <= start { return "The end date must be after the start date." }
        if end < today { return "The end date can't be in the past." }
        if end > start.daysAgo(-Self.maxDays) { return "A challenge can last up to \(Self.maxDays) days." }
        return nil
    }

    /// Puts the checked form into a draft for the next step.
    private func makeDraft() -> ChallengeDraft? {
        guard let target = Format.parse(targetText) else { return nil }
        return ChallengeDraft(
            name: name.trimmingCharacters(in: .whitespaces),
            type: type,
            targetPerParticipant: target,
            startDate: startDate.startOfDay,
            endDate: endDate.startOfDay,
            visibility: visibility)
    }

    /// Validates and keeps the draft in the store. Returns true when the member may continue to Invite Friends.
    @discardableResult
    func saveDraft(into store: ChallengeStore) -> Bool {
        showErrors = true
        guard isValid, let draft = makeDraft() else { return false }
        store.draft = draft
        return true
    }

    func discard(from store: ChallengeStore) {
        store.draft = nil
    }
}

// MARK: - Invite Friends

/// Choosing friends to invite.
@MainActor
@Observable
final class InviteFriendsViewModel {
    var search = ""
    private(set) var selected: Set<String> = []

    func toggle(_ memberID: String) {
        if selected.contains(memberID) { selected.remove(memberID) } else { selected.insert(memberID) }
    }

    /// Accepted friends only, minus anyone already in (or already invited to) an existing challenge,
    /// filtered by the search text.
    func candidates(social: SocialStore, challenge: Challenge?) -> [Member] {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        return social.friends.filter { friend in
            if let challenge, challenge.totals[friend.id] != nil || challenge.pendingInviteeIDs.contains(friend.id) {
                return false
            }
            return query.isEmpty || friend.displayName.lowercased().contains(query)
        }
    }

    /// Friends who can't be invited again, shown as "Already invited" for an existing challenge.
    func alreadyInvited(social: SocialStore, challenge: Challenge?) -> [Member] {
        guard let challenge else { return [] }
        return social.friends.filter { challenge.totals[$0.id] != nil || challenge.pendingInviteeIDs.contains($0.id) }
    }

    /// The text that counts the chosen friends.
    var countText: String {
        switch selected.count {
        case 0: return "No friends selected yet"
        case 1: return "1 friend selected"
        default: return "\(selected.count) friends selected"
        }
    }

    /// Publishes the saved draft and sends the invitations. Returns the new challenge, or nil if there is no draft.
    func createAndSend(into store: ChallengeStore, notifications: NotificationStore) -> Challenge? {
        guard let draft = store.draft else { return nil }
        return store.createChallenge(from: draft, inviting: Array(selected), notifications: notifications)
    }

    /// Adds invitations to a challenge that already exists.
    func sendMore(to challengeID: String, into store: ChallengeStore) {
        store.invite(Array(selected), to: challengeID)
    }
}

// MARK: - Challenge Details (progress entry)

/// Adding progress on the challenge screen.
@MainActor
@Observable
final class ChallengeDetailsViewModel {
    var progressText = ""
    private(set) var progressError: String?

    /// Validates the number and adds it to the member's total. Returns true when it was added.
    @discardableResult
    func addProgress(to challenge: Challenge, into store: ChallengeStore, notifications: NotificationStore) -> Bool {
        let trimmed = progressText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            progressError = "Enter how much you completed."
            return false
        }
        let example = challenge.type == .steps ? 2_500 : 5.0
        if let problem = ChallengeFormat.numberProblem(trimmed, type: challenge.type, example: example) {
            progressError = problem
            return false
        }
        guard let value = Format.parse(trimmed), value <= challenge.targetPerParticipant * 2 else {
            progressError = "That looks too large for one entry."
            return false
        }
        store.addProgress(value, to: challenge.id, notifications: notifications)
        progressText = ""
        progressError = nil
        return true
    }

    func clearError() { progressError = nil }

    /// Plain-language remaining amount: "8,800 steps to go" / "Target reached".
    static func remainingText(for challenge: Challenge, total: Double) -> String {
        let remaining = challenge.targetPerParticipant - total
        return remaining > 0 ? "\(challenge.amountText(remaining)) to go" : "Target reached"
    }
}

// MARK: - Results

/// The text used when a finished challenge is shared.
enum ChallengeResultsSummary {
    /// "I finished 2nd in Weekend Warriors with 4 workouts …" — pre-fills Create Post.
    static func shareText(for challenge: Challenge, rank: Int?, total: Double) -> String {
        var text = "Challenge complete: \(challenge.name)."
        if let rank {
            text += " I finished \(ChallengeStore.ordinal(rank)) with \(challenge.amountText(total))."
        }
        if total >= challenge.targetPerParticipant {
            text += " Target reached! 🎉"
        }
        return text
    }
}
