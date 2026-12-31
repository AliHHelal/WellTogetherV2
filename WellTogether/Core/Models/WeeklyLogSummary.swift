import Foundation

/// Totals for the last 7 days, used by the analytics screen and (only if the member turns it on) the AI assistant.
///
/// PRIVACY: totals and averages only. Never add names, notes, moods, food names or dates here,
/// because free AI models may log what they are sent.
struct WeeklyLogSummary: Equatable {
    var workouts = 0
    var weeklyWorkoutTarget = 0
    var workoutMinutes = 0
    /// Averages use only the days that were logged. nil = nothing logged.
    var averageCalories: Double?
    var averageWaterML: Double?
    var averageSleepHours: Double?
    var averageSteps: Double?
    var activeMinutes = 0

    /// True when nothing was logged in the week.
    var isEmpty: Bool {
        workouts == 0 && averageCalories == nil && averageWaterML == nil
            && averageSleepHours == nil && averageSteps == nil && activeMinutes == 0
    }

    /// One line of plain numbers for the AI request.
    var promptText: String {
        var parts = ["workouts \(workouts) of \(weeklyWorkoutTarget) planned", "workout minutes \(workoutMinutes)"]
        if let averageCalories { parts.append("average \(Int(averageCalories.rounded())) kcal a day") }
        if let averageWaterML { parts.append("average water \(Int(averageWaterML.rounded())) ml a day") }
        if let averageSleepHours { parts.append("average sleep \(Format.number(averageSleepHours, decimals: 1)) hours") }
        if let averageSteps { parts.append("average \(Int(averageSteps.rounded())) steps a day") }
        if activeMinutes > 0 { parts.append("active minutes \(activeMinutes)") }
        return "Last 7 days: " + parts.joined(separator: ", ") + "."
    }

    /// The average of the days that have a value. Empty days are not counted as zero.
    static func average(_ values: [Double]) -> Double? {
        let logged = values.filter { $0 > 0 }
        return logged.isEmpty ? nil : logged.reduce(0, +) / Double(logged.count)
    }
}
