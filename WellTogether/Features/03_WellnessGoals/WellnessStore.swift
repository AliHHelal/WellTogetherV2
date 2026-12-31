import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ WellnessStore — goals + daily check-ins (water, sleep, mood, custom).    │
// │ OWNER: Amjad Hussain (Feature 3). Saved to UserDefaults.                 │
// │                                                                          │
// │ Read by: Home, Progress Analytics, Achievement Badges, and (later) the   │
// │ advisor's Member Progress screen — advisors may see check-ins.           │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the goals and the daily check-ins.
@Observable
final class WellnessStore {
    private(set) var goals: [WellnessGoal]
    private(set) var checkIns: [String: DailyCheckIn]   // key = Date.dayKey

    /// Online: sends the change to the database (NutritionWellnessCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let goalsKey = "wellness.goals"
    private static let checkInsKey = "wellness.checkins"

    /// Loads the saved goals and check-ins. Demo mode starts with sample ones.
    init() {
        let savedGoals = Persistence.load([WellnessGoal].self, key: Self.goalsKey)
        let savedCheckIns = Persistence.load([String: DailyCheckIn].self, key: Self.checkInsKey)
        if let savedGoals, let savedCheckIns {
            goals = savedGoals
            checkIns = savedCheckIns
        } else if !Persistence.usesDemoData {
            goals = []
            checkIns = [:]
        } else {
            goals = WellnessSeed.goals()
            checkIns = WellnessSeed.checkIns()
            Persistence.save(goals, key: Self.goalsKey)
            Persistence.save(checkIns, key: Self.checkInsKey)
        }
    }

    // MARK: Lookups

    func goal(id: String) -> WellnessGoal? { goals.first { $0.id == id } }

    var waterGoal: WellnessGoal? { goals.first { $0.category == .water } }
    var sleepGoal: WellnessGoal? { goals.first { $0.category == .sleep } }

    var customGoals: [WellnessGoal] { goals.filter { !$0.category.hasFixedUnit } }
    var customGoalCount: Int { goals.filter { !$0.isBuiltIn }.count }

    /// Goals whose start date has arrived and that are not paused.
    var activeGoals: [WellnessGoal] {
        let today = Date().startOfDay
        return goals.filter { $0.startDate.startOfDay <= today && !$0.isPaused }
    }

    var pausedGoals: [WellnessGoal] { goals.filter(\.isPaused) }

    /// Goals created with a start date in the future.
    var upcomingGoals: [WellnessGoal] {
        let today = Date().startOfDay
        return goals.filter { $0.startDate.startOfDay > today && !$0.isPaused }
    }

    // MARK: Today

    var todayCheckIn: DailyCheckIn? { checkIns[Date().dayKey] }
    var todayWaterML: Double { todayCheckIn?.waterML ?? 0 }
    var todaySleepHours: Double { todayCheckIn?.sleepHours ?? 0 }

    /// Active targets = every active goal + the daily mood check-in.
    var activeTargetCount: Int { activeGoals.count + 1 }

    /// Complete today = goals that met their target + mood logged.
    var completedTodayCount: Int {
        activeGoals.filter { isMet($0, on: Date()) }.count + (todayCheckIn?.mood != nil ? 1 : 0)
    }

    /// Most recent self-reported mood (not a diagnosis).
    var latestMood: (mood: Mood, date: Date)? {
        let entries = checkIns.values
            .compactMap { checkIn -> (Mood, Date)? in
                guard let mood = checkIn.mood else { return nil }
                return (mood, checkIn.date)
            }
            .sorted { $0.1 > $1.1 }
        guard let latest = entries.first else { return nil }
        return (latest.0, latest.1)
    }

    // MARK: Per-goal values

    /// What was logged for this goal on this day.
    func value(for goal: WellnessGoal, on date: Date) -> Double {
        guard let checkIn = checkIns[date.dayKey] else { return 0 }
        switch goal.category {
        case .water: return checkIn.waterML
        case .sleep: return checkIn.sleepHours
        default: return checkIn.customValues[goal.id] ?? 0
        }
    }

    /// How much of the target is done, from 0 to 1.
    func fraction(for goal: WellnessGoal, on date: Date) -> Double {
        guard goal.dailyTarget > 0 else { return 0 }
        return min(1, value(for: goal, on: date) / goal.dailyTarget)
    }

    func isMet(_ goal: WellnessGoal, on date: Date) -> Bool {
        goal.dailyTarget > 0 && value(for: goal, on: date) >= goal.dailyTarget
    }

    /// Newest first. Only days on/after the goal's start date, without paused days.
    func history(for goal: WellnessGoal, days: Int) -> [GoalDayRecord] {
        let today = Date().startOfDay
        let start = goal.startDate.startOfDay
        return (0..<max(days, 0)).compactMap { offset -> GoalDayRecord? in
            let day = today.daysAgo(offset)
            guard day >= start, !goal.wasPaused(on: day) else { return nil }
            let amount = value(for: goal, on: day)
            return GoalDayRecord(date: day, value: amount, met: goal.dailyTarget > 0 && amount >= goal.dailyTarget)
        }
    }

    /// "Weekly consistency": fully completed days in the last 7.
    func weeklyConsistency(for goal: WellnessGoal) -> (met: Int, days: Int) {
        let week = history(for: goal, days: 7)
        return (week.filter { $0.met }.count, week.count)
    }

    /// Days in a row this goal was met. Today only counts once it is met, and paused days are skipped.
    func currentStreak(for goal: WellnessGoal) -> Int {
        var streak = 0
        for (index, record) in history(for: goal, days: 365).enumerated() {
            if record.met { streak += 1; continue }
            if index == 0 && record.date.isSameDay(as: Date()) { continue }   // today isn't over yet
            break
        }
        return streak
    }

    /// The longest run of met days in the last year.
    func bestStreak(for goal: WellnessGoal) -> Int {
        var best = 0
        var run = 0
        for record in history(for: goal, days: 365) {
            run = record.met ? run + 1 : 0
            best = max(best, run)
        }
        return best
    }

    // MARK: Badge inputs

    /// Total days (all time) the built-in goal of this category was met.
    func daysMet(_ category: GoalCategory) -> Int {
        guard let goal = goals.first(where: { $0.category == category }), goal.dailyTarget > 0 else { return 0 }
        return checkIns.values.filter { checkIn in
            let amount = category == .water ? checkIn.waterML : checkIn.sleepHours
            return amount >= goal.dailyTarget
        }.count
    }

    /// Consecutive days with a check-in, counting back from today (or yesterday if today isn't logged yet).
    var checkInStreak: Int {
        var day = Date().startOfDay
        if checkIns[day.dayKey] == nil { day = day.daysAgo(1) }
        var streak = 0
        while checkIns[day.dayKey] != nil {
            streak += 1
            day = day.daysAgo(1)
        }
        return streak
    }

    // MARK: Mutations

    /// Saves the check-in. Each day has only one.
    func saveCheckIn(_ checkIn: DailyCheckIn) {
        var entry = checkIn
        entry.date = checkIn.date.startOfDay
        checkIns[entry.date.dayKey] = entry
        persist()
    }

    /// Adds a goal and sets its reminder.
    func addGoal(_ goal: WellnessGoal) {
        goals.append(goal)
        persist()
        ReminderScheduler.sync(goal: goal)
    }

    /// Replaces a goal with its edited version.
    func updateGoal(_ goal: WellnessGoal) {
        guard let index = goals.firstIndex(where: { $0.id == goal.id }) else { return }
        goals[index] = goal
        persist()
        syncReminder(for: goal)
    }

    /// Pausing hides the goal from today's targets and turns its reminder off until it is resumed.
    func setPaused(_ paused: Bool, goalID: String) {
        guard let index = goals.firstIndex(where: { $0.id == goalID }), goals[index].isPaused != paused else { return }
        if paused {
            goals[index].pausedSince = Date()
        } else if let since = goals[index].pausedSince {
            goals[index].pastPauses = (goals[index].pastPauses ?? []) + [DateInterval(start: min(since, Date()), end: Date())]
            goals[index].pausedSince = nil
        }
        persist()
        syncReminder(for: goals[index])
    }

    /// Deletes a goal the member created. Water and Sleep can only be paused.
    @discardableResult
    func deleteGoal(id: String) -> Bool {
        guard let goal = goal(id: id), !goal.isBuiltIn else { return false }
        goals.removeAll { $0.id == id }
        persist()
        var silent = goal
        silent.reminderEnabled = false
        ReminderScheduler.sync(goal: silent)
        return true
    }

    /// A paused goal gets no reminder.
    private func syncReminder(for goal: WellnessGoal) {
        var copy = goal
        copy.reminderEnabled = goal.reminderEnabled && !goal.isPaused
        ReminderScheduler.sync(goal: copy)
    }

    /// Saves on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(goals, key: Self.goalsKey)
        Persistence.save(checkIns, key: Self.checkInsKey)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(goals remote: [WellnessGoal]) { goals = remote.sorted { $0.startDate < $1.startDate } }
    func apply(checkIns remote: [String: DailyCheckIn]) { checkIns = remote }

    /// A new account starts with the two standard goals, from today.
    func addStandardGoals() {
        guard goals.isEmpty else { return }
        goals = WellnessSeed.goals(start: Date().startOfDay)
        persist()
    }
}

// MARK: - Seed data (first launch only)

/// The two default goals, and sample check-ins for demo mode.
enum WellnessSeed {
    /// Water and sleep: the goals every member starts with.
    static func goals(start: Date = Date().daysAgo(30).startOfDay) -> [WellnessGoal] {
        return [
            WellnessGoal(id: "goal-water", name: "Water", category: .water, dailyTarget: 2000,
                         unit: "ml", startDate: start, reminderEnabled: false, isBuiltIn: true),
            WellnessGoal(id: "goal-sleep", name: "Sleep", category: .sleep, dailyTarget: 8,
                         unit: "hours", startDate: start, reminderEnabled: false, isBuiltIn: true),
        ]
    }

    /// Today + the previous 13 days. Today matches the design doc (1,500 / 2,000 ml · 8 / 8 h · mood Good).
    static func checkIns() -> [String: DailyCheckIn] {
        let water: [Double] = [2000, 1800, 2200, 1500, 2000, 2100, 1900, 1200, 2000, 2300, 1700, 2000, 1600]
        let sleep: [Double] = [7.5, 8, 6.5, 8, 7, 8.5, 8, 6, 7.5, 8, 8, 7, 8]
        let moods: [Mood] = [.good, .great, .okay, .good, .good, .great, .low, .okay, .good, .good, .great, .okay, .good]

        var result: [String: DailyCheckIn] = [:]
        let today = Date().startOfDay
        result[today.dayKey] = DailyCheckIn(date: today, waterML: 1500, sleepHours: 8, mood: .good)

        for index in 0..<13 {
            let day = today.daysAgo(index + 1)
            result[day.dayKey] = DailyCheckIn(date: day, waterML: water[index], sleepHours: sleep[index], mood: moods[index])
        }
        return result
    }
}
