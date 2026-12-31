import SwiftUI

// Weekly trends — Account, Profile & Analytics (Sprint 4)
// OWNER: Ali Hussain
// Reads the member's own logs. It never changes a store.

/// What the chart can show.
enum TrendMetric: String, CaseIterable, Hashable {
    case workouts = "Workouts", steps = "Steps", calories = "Calories", water = "Water", sleep = "Sleep"

    /// The colour of the bars.
    var tint: Color {
        switch self {
        case .workouts: return WTColor.orange
        case .steps, .water: return WTColor.blue
        case .calories: return WTColor.lime
        case .sleep: return WTColor.violet
        }
    }

    /// The sentence that explains the bars.
    var explanation: String {
        switch self {
        case .workouts: return "Workouts saved in each 7 days"
        case .steps: return "Average steps on the days you logged"
        case .calories: return "Average calories on the days you logged"
        case .water: return "Average water on the days you checked in"
        case .sleep: return "Average hours of sleep on the days you checked in"
        }
    }
}

/// Seven days. `value` is nil when nothing was logged, so a gap is never drawn as zero.
struct TrendWeek: Identifiable, Equatable {
    let start: Date
    let value: Double?

    var id: Date { start }
    var label: String { start.dayMonth }
}

/// One value for each of the last weeks.
struct WeeklyTrend {
    let metric: TrendMetric
    /// Oldest first. The last one ends today.
    let weeks: [TrendWeek]
    let target: Double?
    let unit: String

    static let weekOptions = [4, 8, 12]

    /// Works out the value of each week from the member's logs.
    init(metric: TrendMetric, weekCount: Int, env: AppEnvironment) {
        self.metric = metric
        let today = Date().startOfDay
        let volume = env.settings.volumeUnit

        weeks = (0..<weekCount).reversed().map { index in
            let days = (0..<7).map { today.daysAgo(index * 7 + $0) }
            let value: Double?
            switch metric {
            case .workouts:
                value = Double(env.workouts.sessions.filter { session in days.contains { session.date.isSameDay(as: $0) } }.count)
            case .steps:
                value = WeeklyLogSummary.average(days.map { Double(env.activity.day($0).steps) })
            case .calories:
                value = WeeklyLogSummary.average(days.map { env.nutrition.totals(on: $0).calories })
            case .water:
                value = WeeklyLogSummary.average(days.map { env.wellness.checkIns[$0.dayKey]?.waterML ?? 0 }).map(volume.fromML)
            case .sleep:
                value = WeeklyLogSummary.average(days.map { env.wellness.checkIns[$0.dayKey]?.sleepHours ?? 0 })
            }
            return TrendWeek(start: days[6], value: value)
        }

        switch metric {
        case .workouts: target = Double(env.profile.profile.weeklyTarget); unit = "workouts"
        case .steps: target = nil; unit = "steps a day"
        case .calories: target = env.nutrition.targets.calories; unit = "kcal a day"
        case .water: target = env.wellness.waterGoal.map { volume.fromML($0.dailyTarget) }; unit = "\(volume.label) a day"
        case .sleep: target = env.wellness.sleepGoal?.dailyTarget; unit = "hours a night"
        }
    }

    var hasData: Bool { weeks.contains { ($0.value ?? 0) > 0 } }

    /// The value with its unit, or "Not logged".
    func text(_ value: Double?) -> String {
        guard let value else { return "Not logged" }
        return "\(Format.number(value, decimals: metric == .sleep ? 1 : 0)) \(unit)"
    }

    /// Compares the last 7 days with the 7 days before.
    var changeText: String {
        guard weeks.count >= 2, let now = weeks[weeks.count - 1].value, let before = weeks[weeks.count - 2].value else {
            return "Log both weeks to compare them."
        }
        let difference = now - before
        let shown = Format.number(abs(difference), decimals: metric == .sleep ? 1 : 0)
        if shown == "0" { return "About the same as the 7 days before." }
        return "\(shown) \(unit) \(difference > 0 ? "more" : "less") than the 7 days before."
    }
}
