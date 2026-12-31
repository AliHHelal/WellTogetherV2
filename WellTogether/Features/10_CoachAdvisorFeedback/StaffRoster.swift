import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Staff data access (Feature 10 · Sayed Hadi).                             │
// │                                                                          │
// │ The two roles get their data from two SEPARATE builders:                 │
// │   • CoachDataAccess   — takes only WorkoutStore (+ the weekly target).   │
// │   • AdvisorDataAccess — takes only NutritionStore + WellnessStore.       │
// │ So coach screens cannot render meals / check-ins (they never receive     │
// │ those stores) and advisor screens cannot render sets or loads.           │
// │                                                                          │
// │ Online, `StaffRoster.live` holds the assigned members and their data     │
// │ (FeedbackCloudSync fills it; backend/scripts/assign-staff.mjs assigns).  │
// │ Demo mode: "me" has real data from the stores and the other members use  │
// │ the fixed demo summaries below.                                          │
// └──────────────────────────────────────────────────────────────────────────┘

/// One member that a coach or advisor looks after.
struct AssignedMember: Identifiable, Hashable {
    let id: String
    let name: String
}

/// Online: the members assigned to the signed-in coach or advisor.
/// Each member has only the stores that the role may read; the others stay nil.
@Observable
final class StaffLiveData {
    /// The loaded data of one member. A coach has the training part and an advisor the other two.
    struct Record {
        var weeklyTarget = 3
        var workouts: WorkoutStore?        // coach
        var nutrition: NutritionStore?     // advisor
        var wellness: WellnessStore?       // advisor
    }

    var memberIDs: [String] = []
    var records: [String: Record] = [:]
}

/// Knows which members belong to a coach or advisor.
enum StaffRoster {
    /// nil in demo mode and for members.
    static var live: StaffLiveData?

    static let coachMemberIDs = [SocialStore.meID, "u-sara", "u-omar", "u-noor"]
    static let advisorMemberIDs = [SocialStore.meID, "u-sara", "u-omar", "u-layla"]

    /// Online the list comes from Firestore. Demo mode uses fixed members.
    static func memberIDs(for context: StaffContext) -> [String] {
        if let live { return live.memberIDs }
        guard Persistence.usesDemoData else { return [] }
        return context == .coach ? coachMemberIDs : advisorMemberIDs
    }

    /// A plan or targets can be saved for this member (the other demo members have no account).
    static func canPlan(for memberID: String) -> Bool { live != nil || memberID == SocialStore.meID }

    static func isAssigned(_ memberID: String, to context: StaffContext) -> Bool {
        memberIDs(for: context).contains(memberID)
    }

    /// Names come from the profile (for "me") and the public directory (everyone else).
    static func members(for context: StaffContext, meName: String, social: SocialStore) -> [AssignedMember] {
        memberIDs(for: context).map { id in
            AssignedMember(id: id, name: id == SocialStore.meID ? meName : social.name(of: id))
        }
    }

    static func name(of memberID: String, meName: String, social: SocialStore) -> String {
        memberID == SocialStore.meID ? meName : social.name(of: memberID)
    }
}

/// 7 / 14 / 30 days (Figma "Member Progress period").
enum ReviewPeriod: Int, CaseIterable, Hashable {
    case week = 7
    case twoWeeks = 14
    case month = 30

    var title: String { "\(rawValue) days" }
}

// MARK: - Coach: training only

/// One workout in a coach's overview.
struct TrainingSessionSummary: Identifiable, Hashable {
    let id: String
    let name: String
    let date: Date
    let minutes: Int
    let sets: Int
    let volumeKg: Double
}

/// A member's training over the chosen period.
struct TrainingSummary: Hashable {
    let weeklyTarget: Int
    let sessionsThisWeek: Int
    let sessions: [TrainingSessionSummary]   // in the period, newest first

    var minutes: Int { sessions.reduce(0) { $0 + $1.minutes } }
    var volumeKg: Double { sessions.reduce(0) { $0 + $1.volumeKg } }
    var latest: TrainingSessionSummary? { sessions.first }
    var weekText: String { "\(sessionsThisWeek) of \(weeklyTarget) sessions this week" }
}

/// The only way a coach's screen gets member data. It has no meals or check-ins.
enum CoachDataAccess {
    /// Training data ONLY. There is deliberately no nutrition or wellness parameter.
    static func training(for memberID: String, period: ReviewPeriod,
                         workouts: WorkoutStore, myWeeklyTarget: Int) -> TrainingSummary {
        let start = Date().startOfDay.daysAgo(period.rawValue - 1)
        let week = Date().weekInterval
        let record = StaffRoster.live?.records[memberID]

        if memberID == SocialStore.meID || StaffRoster.live != nil {
            let workouts = record?.workouts ?? workouts
            let myWeeklyTarget = record?.weeklyTarget ?? myWeeklyTarget
            let all = workouts.sortedSessions.map {
                TrainingSessionSummary(id: $0.id, name: $0.name, date: $0.date, minutes: $0.durationMinutes,
                                       sets: $0.totalSets, volumeKg: $0.volumeKg)
            }
            return TrainingSummary(weeklyTarget: max(1, myWeeklyTarget),
                                   sessionsThisWeek: all.filter { week.contains($0.date) }.count,
                                   sessions: all.filter { $0.date >= start })
        }

        let demo = StaffDemoData.training[memberID] ?? DemoTraining(target: 3, sessions: [])
        let all = demo.sessions.enumerated().map { index, item in
            TrainingSessionSummary(id: "\(memberID)-ws-\(index)", name: item.name, date: Date().daysAgo(item.daysAgo),
                                   minutes: item.minutes, sets: item.sets, volumeKg: item.volume)
        }.sorted { $0.date > $1.date }
        return TrainingSummary(weeklyTarget: demo.target,
                               sessionsThisWeek: all.filter { week.contains($0.date) }.count,
                               sessions: all.filter { $0.date >= start })
    }
}

// MARK: - Advisor: nutrition + wellness only

/// One check-in in an advisor's overview.
struct CheckInSummary: Identifiable, Hashable {
    var id: Date { date }
    let date: Date
    let mood: String?
    let waterML: Double
    let sleepHours: Double
}

/// A member's nutrition and wellness over the chosen period.
struct NutritionWellnessSummary: Hashable {
    let averageCalories: Double?
    let calorieGoal: Double
    let daysLogged: Int
    let averageWaterML: Double?
    let waterTargetML: Double
    let averageSleepHours: Double?
    let hydrationDaysMet: Int
    let periodDays: Int
    let checkInStreak: Int
    let checkedInToday: Bool
    let recentCheckIns: [CheckInSummary]   // newest first
    let goalNames: [String]

    /// The line shown under the member's name.
    var rowText: String {
        if checkedInToday { return "Check-in logged today" }
        return "Hydration \(hydrationDaysMet) of \(min(periodDays, 7)) days"
    }
}

/// The only way an advisor's screen gets member data. It has no workouts.
enum AdvisorDataAccess {
    /// The member's daily targets, for the targets form.
    static func targets(for memberID: String, nutrition: NutritionStore) -> NutritionTargets {
        StaffRoster.live?.records[memberID]?.nutrition?.targets ?? nutrition.targets
    }

    /// Nutrition and wellness ONLY. There is deliberately no WorkoutStore parameter.
    static func nutritionWellness(for memberID: String, period: ReviewPeriod,
                                  nutrition: NutritionStore, wellness: WellnessStore) -> NutritionWellnessSummary {
        let days = (0..<period.rawValue).map { Date().startOfDay.daysAgo($0) }
        let record = StaffRoster.live?.records[memberID]

        if memberID == SocialStore.meID || StaffRoster.live != nil {
            let nutrition = record?.nutrition ?? nutrition
            let wellness = record?.wellness ?? wellness
            let calorieDays = days.map { nutrition.totals(on: $0).calories }.filter { $0 > 0 }
            let checkIns = days.compactMap { wellness.checkIns[$0.dayKey] }
            let water = checkIns.map(\.waterML).filter { $0 > 0 }
            let sleep = checkIns.map(\.sleepHours).filter { $0 > 0 }
            let waterTarget = wellness.waterGoal?.dailyTarget ?? 2000
            let lastWeek = days.prefix(7).compactMap { wellness.checkIns[$0.dayKey] }
            return NutritionWellnessSummary(
                averageCalories: average(calorieDays),
                calorieGoal: nutrition.targets.calories,
                daysLogged: calorieDays.count,
                averageWaterML: average(water),
                waterTargetML: waterTarget,
                averageSleepHours: average(sleep),
                hydrationDaysMet: lastWeek.filter { $0.waterML >= waterTarget }.count,
                periodDays: period.rawValue,
                checkInStreak: wellness.checkInStreak,
                checkedInToday: wellness.todayCheckIn != nil,
                recentCheckIns: checkIns.sorted { $0.date > $1.date }.prefix(5).map {
                    CheckInSummary(date: $0.date, mood: $0.mood?.title, waterML: $0.waterML, sleepHours: $0.sleepHours)
                },
                goalNames: wellness.activeGoals.map(\.name))
        }

        let demo = StaffDemoData.wellness[memberID] ?? StaffDemoData.emptyWellness
        let inPeriod = demo.checkIns.filter { $0.daysAgo < period.rawValue }
        let checkIns = inPeriod.map {
            CheckInSummary(date: Date().startOfDay.daysAgo($0.daysAgo), mood: $0.mood, waterML: $0.water, sleepHours: $0.sleep)
        }.sorted { $0.date > $1.date }
        return NutritionWellnessSummary(
            averageCalories: demo.averageCalories,
            calorieGoal: demo.calorieGoal,
            daysLogged: min(demo.daysLogged, period.rawValue),
            averageWaterML: average(checkIns.map(\.waterML)),
            waterTargetML: 2000,
            averageSleepHours: average(checkIns.map(\.sleepHours)),
            hydrationDaysMet: demo.checkIns.filter { $0.daysAgo < 7 && $0.water >= 2000 }.count,
            periodDays: period.rawValue,
            checkInStreak: demo.streak,
            checkedInToday: demo.checkIns.contains { $0.daysAgo == 0 },
            recentCheckIns: Array(checkIns.prefix(5)),
            goalNames: demo.goals)
    }

    private static func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}

// MARK: - Demo summaries for the other assigned members

/// One sample workout.
struct DemoSession {
    let name: String
    let daysAgo: Int
    let minutes: Int
    let sets: Int
    let volume: Double
}

/// One member's sample training.
struct DemoTraining {
    let target: Int
    let sessions: [DemoSession]
}

/// One sample check-in.
struct DemoCheckIn {
    let daysAgo: Int
    let mood: String?
    let water: Double
    let sleep: Double
}

/// One member's sample nutrition and wellness.
struct DemoWellness {
    let averageCalories: Double?
    let calorieGoal: Double
    let daysLogged: Int
    let streak: Int
    let goals: [String]
    let checkIns: [DemoCheckIn]
}

/// Sample members for the staff screens in demo mode.
enum StaffDemoData {
    static let training: [String: DemoTraining] = [
        "u-sara": DemoTraining(target: 4, sessions: [
            DemoSession(name: "Lower Body", daysAgo: 2, minutes: 50, sets: 14, volume: 3900),
            DemoSession(name: "Yoga Flow", daysAgo: 5, minutes: 35, sets: 0, volume: 0),
            DemoSession(name: "Upper Body", daysAgo: 9, minutes: 45, sets: 12, volume: 2600),
        ]),
        "u-omar": DemoTraining(target: 3, sessions: [
            DemoSession(name: "Easy Run + Core", daysAgo: 0, minutes: 40, sets: 6, volume: 0),
            DemoSession(name: "Full Body A", daysAgo: 1, minutes: 45, sets: 12, volume: 2900),
            DemoSession(name: "Full Body B", daysAgo: 3, minutes: 42, sets: 11, volume: 2750),
            DemoSession(name: "Long Run", daysAgo: 8, minutes: 60, sets: 0, volume: 0),
        ]),
        "u-noor": DemoTraining(target: 3, sessions: [
            DemoSession(name: "Walk + Mobility", daysAgo: 6, minutes: 30, sets: 4, volume: 0),
        ]),
    ]

    static let emptyWellness = DemoWellness(averageCalories: nil, calorieGoal: 2000, daysLogged: 0, streak: 0,
                                            goals: [], checkIns: [])

    static let wellness: [String: DemoWellness] = [
        "u-sara": DemoWellness(averageCalories: 1850, calorieGoal: 2100, daysLogged: 9, streak: 0,
                               goals: ["Water 2,000 ml", "Sleep 8 h"], checkIns: [
                                   DemoCheckIn(daysAgo: 2, mood: "Good", water: 1900, sleep: 7.5),
                                   DemoCheckIn(daysAgo: 3, mood: "Okay", water: 1500, sleep: 6.5),
                                   DemoCheckIn(daysAgo: 5, mood: "Good", water: 2100, sleep: 7.8),
                               ]),
        "u-omar": DemoWellness(averageCalories: 2250, calorieGoal: 2400, daysLogged: 12, streak: 5,
                               goals: ["Water 2,000 ml", "Evening walk"], checkIns: [
                                   DemoCheckIn(daysAgo: 0, mood: "Great", water: 2200, sleep: 7.2),
                                   DemoCheckIn(daysAgo: 1, mood: "Good", water: 2000, sleep: 7.0),
                                   DemoCheckIn(daysAgo: 2, mood: "Good", water: 2100, sleep: 7.4),
                                   DemoCheckIn(daysAgo: 3, mood: "Okay", water: 1600, sleep: 6.8),
                                   DemoCheckIn(daysAgo: 4, mood: "Good", water: 2050, sleep: 7.1),
                               ]),
        "u-layla": DemoWellness(averageCalories: 1700, calorieGoal: 1900, daysLogged: 6, streak: 3,
                                goals: ["Water 2,500 ml"], checkIns: [
                                    DemoCheckIn(daysAgo: 0, mood: "Good", water: 2600, sleep: 8.0),
                                    DemoCheckIn(daysAgo: 1, mood: "Great", water: 2500, sleep: 7.6),
                                    DemoCheckIn(daysAgo: 2, mood: "Okay", water: 2300, sleep: 6.9),
                                ]),
    ]
}
