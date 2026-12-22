import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Achievement Badges — models + catalogue.  OWNER: Ali Hussain (Feature 8) │
// │                                                                          │
// │ Badges are RULE-BASED: each one watches a single number (a BadgeMetric)  │
// │ and unlocks when it reaches `target`. The numbers come from the other    │
// │ features through `AppEnvironment.badgeInputs`.                           │
// │                                                                          │
// │ To add a badge: add a metric (if needed) + a line in `BadgeCatalog.all`. │
// └──────────────────────────────────────────────────────────────────────────┘

enum BadgeMetric: String, Codable, Hashable {
    case workoutsTotal
    case workoutsThisWeek
    case waterDaysMet
    case sleepDaysMet
    case checkInStreak
    case groupsJoined
    case groupPosts
    case friendsCount
    case mealDaysLogged
    case goalsCreated
    case bestDaySteps
    case challengesFinished
    case challengesWon
}

struct BadgeInputs {
    var values: [BadgeMetric: Int]
    subscript(metric: BadgeMetric) -> Int { values[metric] ?? 0 }
}

struct BadgeDefinition: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String
    /// One line shown in lists ("Logged your first session").
    let summary: String
    /// Exactly how it is earned (shown in Badge Details).
    let howToEarn: String
    let metric: BadgeMetric
    let target: Int
    /// Completes "1 of 3 ___", e.g. "sessions this week".
    let unit: String
}

enum BadgeCatalog {
    static let all: [BadgeDefinition] = [
        BadgeDefinition(id: "first_workout", title: "First Workout", symbol: "medal.fill",
                        summary: "Logged your first session",
                        howToEarn: "Save your first workout in Workout Tracking.",
                        metric: .workoutsTotal, target: 1, unit: "workouts saved"),
        BadgeDefinition(id: "streak_7", title: "7-Day Streak", symbol: "flame.fill",
                        summary: "Active 7 days in a row",
                        howToEarn: "Complete the Daily Wellness Check-In 7 days in a row.",
                        metric: .checkInStreak, target: 7, unit: "days in a row"),
        BadgeDefinition(id: "hydration_hero", title: "Hydration Hero", symbol: "drop.fill",
                        summary: "Hit water goal 5 days",
                        howToEarn: "Reach your daily water target on 5 different days.",
                        metric: .waterDaysMet, target: 5, unit: "days"),
        BadgeDefinition(id: "three_in_week", title: "3 Workouts in a Week", symbol: "figure.strengthtraining.traditional",
                        summary: "Three sessions in one week",
                        howToEarn: "Save 3 workouts within the same calendar week.",
                        metric: .workoutsThisWeek, target: 3, unit: "sessions this week"),
        BadgeDefinition(id: "community_starter", title: "Community Starter", symbol: "person.3.fill",
                        summary: "Join a group",
                        howToEarn: "Join any community group.",
                        metric: .groupsJoined, target: 1, unit: "groups joined"),
        BadgeDefinition(id: "rested", title: "Rested Regular", symbol: "moon.stars.fill",
                        summary: "Hit sleep goal 10 days",
                        howToEarn: "Reach your nightly sleep target on 10 different days.",
                        metric: .sleepDaysMet, target: 10, unit: "days"),
        BadgeDefinition(id: "workout_regular", title: "Workout Regular", symbol: "bolt.fill",
                        summary: "Ten sessions logged",
                        howToEarn: "Save 10 workouts in total.",
                        metric: .workoutsTotal, target: 10, unit: "workouts saved"),
        BadgeDefinition(id: "food_logger", title: "Food Logger", symbol: "fork.knife",
                        summary: "Meals logged on 7 days",
                        howToEarn: "Log at least one meal on 7 different days.",
                        metric: .mealDaysLogged, target: 7, unit: "days logged"),
        BadgeDefinition(id: "team_player", title: "Team Player", symbol: "person.2.fill",
                        summary: "Five friends added",
                        howToEarn: "Have 5 accepted friends.",
                        metric: .friendsCount, target: 5, unit: "friends"),
        BadgeDefinition(id: "goal_setter", title: "Goal Setter", symbol: "target",
                        summary: "Created your own goal",
                        howToEarn: "Create a custom wellness goal of your own.",
                        metric: .goalsCreated, target: 1, unit: "custom goals"),
        BadgeDefinition(id: "community_voice", title: "Community Voice", symbol: "text.bubble.fill",
                        summary: "Three group posts",
                        howToEarn: "Publish 3 posts in community groups.",
                        metric: .groupPosts, target: 3, unit: "group posts"),
    ]

    static func badge(id: String) -> BadgeDefinition? {
        all.first { $0.id == id }
    }
}

/// A badge + how far the member has got.
struct BadgeStatus: Identifiable, Hashable {
    let badge: BadgeDefinition
    let current: Int
    let isEarned: Bool
    let earnedDate: Date?

    var id: String { badge.id }
    var capped: Int { min(current, badge.target) }
    var fraction: Double { badge.target > 0 ? min(1, Double(current) / Double(badge.target)) : 0 }
    var remaining: Int { max(0, badge.target - current) }

    /// "1 of 3 sessions this week"
    var progressText: String { "\(capped) of \(badge.target) \(badge.unit)" }
}

enum BadgeFilter: String, CaseIterable, Hashable {
    case all = "All"
    case unlocked = "Unlocked"
    case locked = "Locked"
}
