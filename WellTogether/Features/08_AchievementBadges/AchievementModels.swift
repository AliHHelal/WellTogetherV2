import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Achievement Badges — models + catalogue.  OWNER: Hussain Ibrahim (F8)    │
// │                                                                          │
// │ Badges are RULE-BASED: each one watches a single number (a BadgeMetric)  │
// │ and unlocks when it reaches `target`. The numbers come from the other    │
// │ features through `AppEnvironment.badgeInputs`.                           │
// │                                                                          │
// │ To add a badge: add a metric (if needed) + a line in `BadgeCatalog.all`. │
// └──────────────────────────────────────────────────────────────────────────┘

/// What a badge counts, for example saved workouts.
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

/// The member's current number for each thing a badge counts.
struct BadgeInputs {
    var values: [BadgeMetric: Int]
    subscript(metric: BadgeMetric) -> Int { values[metric] ?? 0 }
}

/// One badge and what is needed to earn it.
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
    /// Points towards the member's level: harder badges are worth more.
    var points: Int = 10
}

/// The reward for collecting badges. A level is worked out from the points of earned badges, so it never needs saving.
struct AchievementLevel: Identifiable, Hashable {
    let number: Int
    let title: String
    let minPoints: Int
    var id: Int { number }

    static let all: [AchievementLevel] = [
        AchievementLevel(number: 1, title: "Starter", minPoints: 0),
        AchievementLevel(number: 2, title: "Regular", minPoints: 30),
        AchievementLevel(number: 3, title: "Committed", minPoints: 80),
        AchievementLevel(number: 4, title: "Strong", minPoints: 160),
        AchievementLevel(number: 5, title: "Champion", minPoints: 260),
    ]

    static func current(points: Int) -> AchievementLevel { all.last { $0.minPoints <= points } ?? all[0] }
    /// nil at the top level.
    static func next(points: Int) -> AchievementLevel? { all.first { $0.minPoints > points } }
}

/// The list of all badges.
enum BadgeCatalog {
    static let all: [BadgeDefinition] = [
        BadgeDefinition(id: "first_workout", title: "First Workout", symbol: "medal.fill",
                        summary: "Logged your first session",
                        howToEarn: "Save your first workout in Workout Tracking.",
                        metric: .workoutsTotal, target: 1, unit: "workouts saved"),
        BadgeDefinition(id: "streak_7", title: "7-Day Streak", symbol: "flame.fill",
                        summary: "Active 7 days in a row",
                        howToEarn: "Complete the Daily Wellness Check-In 7 days in a row.",
                        metric: .checkInStreak, target: 7, unit: "days in a row", points: 20),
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
                        metric: .sleepDaysMet, target: 10, unit: "days", points: 20),
        BadgeDefinition(id: "workout_regular", title: "Workout Regular", symbol: "bolt.fill",
                        summary: "Ten sessions logged",
                        howToEarn: "Save 10 workouts in total.",
                        metric: .workoutsTotal, target: 10, unit: "workouts saved", points: 20),
        BadgeDefinition(id: "workout_50", title: "Fifty Strong", symbol: "dumbbell.fill",
                        summary: "Fifty sessions logged",
                        howToEarn: "Save 50 workouts in total.",
                        metric: .workoutsTotal, target: 50, unit: "workouts saved", points: 50),
        BadgeDefinition(id: "streak_30", title: "30-Day Streak", symbol: "calendar",
                        summary: "Active 30 days in a row",
                        howToEarn: "Complete the Daily Wellness Check-In 30 days in a row.",
                        metric: .checkInStreak, target: 30, unit: "days in a row", points: 50),
        BadgeDefinition(id: "steps_10k", title: "10,000 Steps", symbol: "figure.walk",
                        summary: "10,000 steps in one day",
                        howToEarn: "Log at least 10,000 steps in a single day.",
                        metric: .bestDaySteps, target: 10_000, unit: "steps in a day", points: 20),
        BadgeDefinition(id: "challenge_finisher", title: "Challenge Finisher", symbol: "flag.checkered",
                        summary: "Finished a challenge",
                        howToEarn: "Take part in a friend challenge until it ends.",
                        metric: .challengesFinished, target: 1, unit: "challenges finished"),
        BadgeDefinition(id: "challenge_regular", title: "Challenge Regular", symbol: "repeat",
                        summary: "Five challenges finished",
                        howToEarn: "Take part in 5 challenges until they end.",
                        metric: .challengesFinished, target: 5, unit: "challenges finished", points: 30),
        BadgeDefinition(id: "challenge_winner", title: "Challenge Winner", symbol: "trophy.fill",
                        summary: "First place in a challenge",
                        howToEarn: "Finish first in a challenge with at least one other person.",
                        metric: .challengesWon, target: 1, unit: "challenges won", points: 30),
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
    var progressText: String {
        "\(Format.number(Double(capped))) of \(Format.number(Double(badge.target))) \(badge.unit)"
    }
}

/// The filters on the badge screen.
enum BadgeFilter: String, CaseIterable, Hashable {
    case all = "All"
    case unlocked = "Unlocked"
    case locked = "Locked"
}
