import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Weekly review: a summary of the last 7 days and a suggested workout.     │
// │ OWNER: Ali Hussain (Recommendations & AI, Sprint 4)                      │
// │                                                                          │
// │ • The AI service is used only when the member turned sharing on, and it  │
// │   gets totals only (WeeklyLogSummary.promptText).                        │
// │ • Without permission, or when the AI can't answer, the same result is    │
// │   made on the device by fixed rules, and the screen says so.             │
// │ • The AI only picks exercises from our own library. Sets, repetitions    │
// │   and loads come from the app, never from the AI.                        │
// └──────────────────────────────────────────────────────────────────────────┘

/// Makes the weekly summary and the workout plan.
@MainActor
@Observable
final class WeeklyReviewViewModel {
    private(set) var summaryText: String?
    private(set) var summaryIsAI = false
    private(set) var isSummarising = false

    private(set) var plan: WorkoutRoutine?
    private(set) var planIsAI = false
    private(set) var isPlanning = false
    private(set) var savedPlanName: String?
    private(set) var saveFailed = false

    // MARK: Summary

    /// Asks the AI for a summary. Without an answer, the device writes one.
    func makeSummary(_ totals: WeeklyLogSummary, store: RecommendationStore) async {
        guard !isSummarising, !totals.isEmpty else { return }
        isSummarising = true
        defer { isSummarising = false }
        let answer = await store.generate(Self.summaryPrompt(totals))
        summaryIsAI = answer != nil
        summaryText = answer ?? Self.localSummary(totals)
    }

    static func summaryPrompt(_ totals: WeeklyLogSummary) -> String {
        "Write a friendly summary of my week in 3 short sentences, then one small habit to try. Use only these numbers. \(totals.promptText)"
    }

    /// Fixed rules, no network.
    static func localSummary(_ totals: WeeklyLogSummary) -> String {
        var lines: [String] = []
        if totals.workouts == 0 {
            lines.append("You didn't save a workout in the last 7 days. One short session is a good way to restart.")
        } else if totals.workouts >= totals.weeklyWorkoutTarget {
            lines.append("You reached your plan with \(totals.workouts) workouts and \(totals.workoutMinutes) minutes of training. Well done!")
        } else {
            lines.append("You did \(totals.workouts) of \(totals.weeklyWorkoutTarget) planned workouts, \(totals.workoutMinutes) minutes in total.")
        }
        if let sleep = totals.averageSleepHours {
            lines.append("You slept \(Format.number(sleep, decimals: 1)) hours a night on average.")
        }
        if let water = totals.averageWaterML {
            lines.append("You drank about \(Format.number(water)) ml of water a day.")
        }
        if let steps = totals.averageSteps {
            lines.append("You walked about \(Format.number(steps)) steps a day.")
        }
        if totals.averageSleepHours == nil || totals.averageWaterML == nil {
            lines.append("Habit to try: fill in the Daily Wellness Check-In each evening to see your pattern.")
        } else if totals.workouts < totals.weeklyWorkoutTarget {
            lines.append("Habit to try: choose the day of your next workout now.")
        } else {
            lines.append("Habit to try: keep the same training days next week.")
        }
        return lines.joined(separator: " ")
    }

    // MARK: Plan

    /// Asks the AI for a plan and uses only exercises the app knows. Otherwise the device makes the plan.
    func makePlan(_ totals: WeeklyLogSummary, store: RecommendationStore, workouts: WorkoutStore) async {
        guard !isPlanning else { return }
        isPlanning = true
        defer { isPlanning = false }
        savedPlanName = nil
        saveFailed = false

        let preferences = store.preferences
        let pool = RecommendationEngine.eligible(preferences, workouts.exercises)
        let count = min(RecommendationEngine.exerciseCount(for: preferences.sessionMinutes), pool.count)

        var picked: [Exercise]?
        if let prompt = Self.planPrompt(preferences, pool: pool, count: count, totals: totals),
           let answer = await store.generate(prompt) {
            picked = Self.parseChoice(answer, pool: pool, count: count)
        }
        planIsAI = picked != nil
        let exercises = picked ?? store.recommendation(id: "rec-workout-main", exercises: workouts.exercises)?
            .exerciseIDs.compactMap(workouts.exercise(id:)) ?? []

        let level: (sets: Int, reps: Int) = switch preferences.experience {
        case .beginner: (2, 10)
        case .intermediate: (3, 10)
        case .advanced: (4, 8)
        }
        plan = exercises.isEmpty ? nil : WorkoutRoutine(
            name: "Suggested plan · \(preferences.sessionMinutes) min",
            exercises: exercises.map { exercise in
                RoutineExercise(exerciseID: exercise.id, sets: level.sets, reps: level.reps,
                                loadKg: Self.lastLoad(of: exercise, in: workouts))
            },
            source: .assistant,
            note: "Loads come from your last sessions. Change anything that doesn't feel right.")
    }

    /// Numbered exercises from our own library; nil if it doesn't fit in one message (500 characters).
    static func planPrompt(_ preferences: RecommendationPreferences, pool: [Exercise], count: Int, totals: WeeklyLogSummary) -> String? {
        guard count > 0 else { return nil }
        let list = pool.enumerated().map { "\($0.offset + 1) \($0.element.name)" }.joined(separator: ", ")
        let start = "Choose exactly \(count) different exercises for a balanced \(preferences.sessionMinutes) minute \(preferences.experience.title.lowercased()) workout. Reply with only their numbers separated by commas, no words. \(list)."
        guard start.count <= 500 else { return nil }
        let withTotals = "\(start) I did \(totals.workouts) of \(totals.weeklyWorkoutTarget) planned workouts this week."
        return withTotals.count <= 500 ? withTotals : start
    }

    /// Accepts only a plain list of valid numbers. Anything else is rejected and the built-in plan is used.
    static func parseChoice(_ answer: String, pool: [Exercise], count: Int) -> [Exercise]? {
        guard !answer.contains(where: \.isLetter) else { return nil }
        let numbers = answer.split { !$0.isNumber }.compactMap { Int($0) }
        guard numbers.count == count, Set(numbers).count == count,
              numbers.allSatisfy({ (1...pool.count).contains($0) }) else { return nil }
        return numbers.map { pool[$0 - 1] }
    }

    /// The heaviest completed set from the latest session with this exercise.
    private static func lastLoad(of exercise: Exercise, in workouts: WorkoutStore) -> Double {
        for session in workouts.sortedSessions {
            let sets = session.exercises.filter { $0.exerciseID == exercise.id }.flatMap(\.sets).filter(\.completed)
            if let load = sets.map(\.loadKg).max() { return load }
        }
        return exercise.equipment == .bodyweight ? 0 : 5
    }

    /// Adds the plan to the member's routines. It never touches workout history.
    func savePlan(into plans: PlanStore) {
        guard let plan else { return }
        if plans.saveRoutine(plan) {
            savedPlanName = plan.name
            self.plan = nil
        } else {
            saveFailed = true
        }
    }
}
