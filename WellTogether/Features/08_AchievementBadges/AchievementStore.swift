import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ AchievementStore — remembers WHEN each badge was earned.                 │
// │ OWNER: Hussain Ibrahim (Feature 8)                                       │
// │                                                                          │
// │ Progress is always derived live from `AppEnvironment.badgeInputs`.       │
// │ After you save something that could unlock a badge (workout, post, …)    │
// │ call `env.refreshBadges()` so the date is stored and a notification is   │
// │ posted.                                                                  │
// └──────────────────────────────────────────────────────────────────────────┘

/// Remembers which badges are earned, and when.
@Observable
final class AchievementStore {
    private(set) var earnedDates: [String: Date]

    /// Filter on the Achievements Dashboard. History's "Browse Locked Badges" sets it to `.locked`.
    var dashboardFilter: BadgeFilter = .all

    /// Online: sends new badges to the database (ChallengeCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "achievements.earned"

    /// Loads the earned badges. Demo mode starts with three.
    init() {
        if let saved = Persistence.load([String: Date].self, key: Self.key) {
            earnedDates = saved
        } else if !Persistence.usesDemoData {
            earnedDates = [:]
        } else {
            // First launch: three badges already earned, to match the design (First Workout,
            // 7-Day Streak, Hydration Hero).
            let today = Date().startOfDay
            earnedDates = [
                "first_workout": today.daysAgo(12),
                "streak_7": today.daysAgo(6),
                "hydration_hero": today.daysAgo(3),
            ]
            Persistence.save(earnedDates, key: Self.key)
        }
    }

    // MARK: Reading

    /// The progress of one badge. A badge that was earned once stays earned.
    func status(for badge: BadgeDefinition, inputs: BadgeInputs) -> BadgeStatus {
        let current = inputs[badge.metric]
        let met = current >= badge.target
        let stored = earnedDates[badge.id]
        // If the condition is met but we haven't recorded it yet, treat it as earned today.
        let earned = met || stored != nil
        let date = earned ? (stored ?? Date().startOfDay) : nil
        return BadgeStatus(badge: badge, current: current, isEarned: earned, earnedDate: date)
    }

    func statuses(inputs: BadgeInputs) -> [BadgeStatus] {
        BadgeCatalog.all.map { status(for: $0, inputs: inputs) }
    }

    func status(forID id: String, inputs: BadgeInputs) -> BadgeStatus? {
        BadgeCatalog.badge(id: id).map { status(for: $0, inputs: inputs) }
    }

    /// The earned badges, newest first.
    func earned(inputs: BadgeInputs) -> [BadgeStatus] {
        statuses(inputs: inputs)
            .filter { $0.isEarned }
            .sorted { ($0.earnedDate ?? .distantPast) > ($1.earnedDate ?? .distantPast) }
    }

    /// Points from earned badges (decides the level).
    func points(inputs: BadgeInputs) -> Int {
        statuses(inputs: inputs).filter(\.isEarned).reduce(0) { $0 + $1.badge.points }
    }

    // MARK: Writing

    /// Stores the earned date for any badge whose condition is now met. Returns the NEW ones.
    @discardableResult
    func refresh(inputs: BadgeInputs) -> [BadgeDefinition] {
        var newlyEarned: [BadgeDefinition] = []
        for badge in BadgeCatalog.all where earnedDates[badge.id] == nil {
            if inputs[badge.metric] >= badge.target {
                earnedDates[badge.id] = Date().startOfDay
                newlyEarned.append(badge)
            }
        }
        if !newlyEarned.isEmpty {
            Persistence.save(earnedDates, key: Self.key)
            onChange?()
        }
        return newlyEarned
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: [String: Date]) { earnedDates = remote }
}
