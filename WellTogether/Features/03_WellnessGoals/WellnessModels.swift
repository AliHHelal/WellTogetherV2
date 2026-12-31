import SwiftUI

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Wellness Goals — data models.  OWNER: Amjad Hussain (Feature 3)          │
// └──────────────────────────────────────────────────────────────────────────┘

/// The kinds of goal.
enum GoalCategory: String, Codable, CaseIterable, Identifiable, Hashable {
    case water = "Water"
    case sleep = "Sleep"
    case activity = "Activity"
    case mindfulness = "Mindfulness"
    case other = "Other"

    var id: String { rawValue }

    /// The icon of each kind.
    var symbol: String {
        switch self {
        case .water: return "drop.fill"
        case .sleep: return "moon.fill"
        case .activity: return "figure.run"
        case .mindfulness: return "brain.head.profile"
        case .other: return "target"
        }
    }

    /// The colour of each kind.
    var tint: Color {
        switch self {
        case .water, .sleep: return WTColor.blue
        case .activity: return WTColor.orange
        case .mindfulness: return WTColor.violet
        case .other: return WTColor.textSecondary
        }
    }

    /// Water is stored in ml, sleep in hours. The others use whatever unit the member typed.
    var hasFixedUnit: Bool { self == .water || self == .sleep }

    /// The unit filled in when this kind is chosen.
    var defaultUnit: String {
        switch self {
        case .water: return "ml"
        case .sleep: return "hours"
        case .activity: return "minutes"
        case .mindfulness: return "minutes"
        case .other: return "times"
        }
    }

    /// The target filled in when this kind is chosen.
    var defaultTarget: Double {
        switch self {
        case .water: return 2000
        case .sleep: return 8
        case .activity: return 30
        case .mindfulness: return 10
        case .other: return 1
        }
    }
}

/// One goal with its daily target.
struct WellnessGoal: Identifiable, Codable, Hashable {
    var id: String = UUID().uuidString
    var name: String
    var category: GoalCategory
    /// Water: ml. Sleep: hours. Others: in `unit`.
    var dailyTarget: Double
    /// Only used for activity / mindfulness / other goals.
    var unit: String
    var startDate: Date
    var reminderEnabled: Bool
    /// The default Water and Sleep goals can be edited but not removed.
    var isBuiltIn: Bool = false
    /// Set while the goal is paused. Optional so goals saved by an older version still load.
    var pausedSince: Date? = nil
    /// Finished pauses, so those days never count as missed.
    var pastPauses: [DateInterval]? = nil

    var isPaused: Bool { pausedSince != nil }

    /// True when the goal was paused on this day, so the day does not count as missed.
    func wasPaused(on day: Date) -> Bool {
        let day = day.startOfDay
        if let pausedSince, day >= pausedSince.startOfDay { return true }
        return (pastPauses ?? []).contains { day >= $0.start.startOfDay && day < $0.end.startOfDay }
    }
}

/// Plain-language mood. A self-report, never a diagnosis.
enum Mood: String, Codable, CaseIterable, Identifiable, Hashable {
    case great, good, okay, low, stressed

    var id: String { rawValue }

    /// The mood's name.
    var title: String {
        switch self {
        case .great: return "Great"
        case .good: return "Good"
        case .okay: return "Okay"
        case .low: return "Low"
        case .stressed: return "Stressed"
        }
    }

    /// The mood's face.
    var emoji: String {
        switch self {
        case .great: return "😄"
        case .good: return "🙂"
        case .okay: return "😐"
        case .low: return "😔"
        case .stressed: return "😣"
        }
    }
}

/// One day's check-in.
struct DailyCheckIn: Codable, Hashable {
    /// Start of the day this entry is for.
    var date: Date
    var waterML: Double = 0
    var sleepHours: Double = 0
    var mood: Mood? = nil
    /// Private note. Only shared inside the permitted advisor context.
    var note: String = ""
    /// Values for custom goals, keyed by goal id.
    var customValues: [String: Double] = [:]
}

/// One row in a goal's history list.
struct GoalDayRecord: Identifiable, Hashable {
    let date: Date
    let value: Double
    let met: Bool
    var id: Date { date }
}
