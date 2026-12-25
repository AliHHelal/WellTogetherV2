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

enum ChallengeFormat {
    /// A number for a text field, with no thousands separator ("70000"). "70,000" would be read back as 70.
    static func field(_ value: Double) -> String {
        value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
    }
}

enum ChallengeNames {
    /// "You" for the signed-in member, otherwise the name from the people directory.
    static func display(_ memberID: String, social: SocialStore) -> String {
        memberID == ChallengeStore.meID ? "You" : social.name(of: memberID)
    }
}

// MARK: - Create Challenge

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
    static let maxTarget = 1_000_000.0

    func setType(_ new: ChallengeType) {
        guard new != type else { return }
        type = new
        targetText = ChallengeFormat.field(new.defaultTarget)
    }

    /// Restores the form when the member comes back from Invite Friends with the draft still saved.
    func load(from store: ChallengeStore) {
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

    var nameError: String? {
        guard showErrors else { return nil }
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty { return "Give your challenge a name." }
        if trimmed.count > Self.maxNameLength { return "Keep the name under \(Self.maxNameLength) characters." }
        return nil
    }

    var targetError: String? {
        guard showErrors else { return nil }
        guard let value = Format.parse(targetText) else { return "Enter a number, for example 70000." }
        if value <= 0 { return "Enter a number greater than 0." }
        if value > Self.maxTarget { return "That target looks too large." }
        return nil
    }

    var dateError: String? {
        guard showErrors else { return nil }
        if endDate.startOfDay <= startDate.startOfDay { return "The end date must be after the start date." }
        return endDate.startOfDay >= Date().startOfDay ? nil : "The end date can't be in the past."
    }

    var isValid: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.count <= Self.maxNameLength else { return false }
        guard let value = Format.parse(targetText), value > 0, value <= Self.maxTarget else { return false }
        return endDate.startOfDay > startDate.startOfDay && endDate.startOfDay >= Date().startOfDay
    }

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
        guard let value = Format.parse(trimmed) else {
            progressError = "Enter a number, for example 2500."
            return false
        }
        guard value > 0 else {
            progressError = "Enter a number greater than 0."
            return false
        }
        guard value <= challenge.targetPerParticipant * 2 else {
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
