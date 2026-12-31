import Foundation

// Rule-based, explainable suggestions. No network, no medical data.
// Everything it returns carries `reasons` so the UI can answer "Why this suggestion?".

/// Makes the suggestions on the device with fixed rules. No AI is used here.
enum RecommendationEngine {

    /// One main workout, one quick workout and one suggestion for each interest.
    static func make(preferences prefs: RecommendationPreferences, exercises: [Exercise]) -> [Recommendation] {
        var result: [Recommendation] = []
        result.append(mainWorkout(prefs, exercises))
        result.append(quickWorkout(prefs, exercises))
        for interest in WellnessInterest.allCases where prefs.interests.contains(interest) {
            result.append(wellnessSuggestion(for: interest, prefs: prefs))
        }
        return result
    }

    // MARK: Workouts

    /// A longer session gets more exercises.
    static func exerciseCount(for minutes: Int) -> Int {
        switch minutes {
        case ..<25: return 3
        case 25..<40: return 4
        case 40..<55: return 5
        default: return 6
        }
    }

    /// Exercises the member can do: matching equipment (bodyweight is always allowed) and not above their level.
    static func eligible(_ prefs: RecommendationPreferences, _ exercises: [Exercise]) -> [Exercise] {
        exercises.filter { exercise in
            exercise.level <= prefs.experience &&
            (exercise.equipment == .bodyweight || prefs.equipment.contains(exercise.equipment))
        }
    }

    /// Picks `count` exercises, rotating through muscle groups so the session is balanced.
    private static func balanced(_ pool: [Exercise], count: Int) -> [Exercise] {
        var byGroup: [MuscleGroup: [Exercise]] = [:]
        for exercise in pool { byGroup[exercise.muscleGroup, default: []].append(exercise) }

        var picked: [Exercise] = []
        var round = 0
        while picked.count < count {
            var addedThisRound = false
            for group in MuscleGroup.allCases {
                if picked.count >= count { break }
                if let list = byGroup[group], round < list.count {
                    picked.append(list[round])
                    addedThisRound = true
                }
            }
            if !addedThisRound { break }
            round += 1
        }
        return picked
    }

    /// The main workout, made for the member's goal, level and equipment.
    private static func mainWorkout(_ prefs: RecommendationPreferences, _ exercises: [Exercise]) -> Recommendation {
        let pool = eligible(prefs, exercises)
        let count = exerciseCount(for: prefs.sessionMinutes)
        let picks = balanced(pool, count: count)

        let title: String
        switch prefs.goal {
        case .buildStrength: title = "Full-Body Strength"
        case .improveFitness: title = "Full-Body Conditioning"
        case .stayActive: title = "Easy Active Session"
        case .supportWellbeing: title = "Gentle Movement Session"
        }

        var reasons = [
            "Your goal is \"\(prefs.goal.title.lowercased())\", so the session is built around that.",
            "You said you are \(prefs.experience.title.lowercased()), so only exercises at or below that level are included.",
            "You have about \(prefs.sessionMinutes) minutes, which fits \(picks.count) exercises.",
        ]
        if prefs.equipment.isEmpty {
            reasons.append("You didn't pick any equipment, so every exercise uses just your bodyweight.")
        } else {
            let names = prefs.equipment.map { $0.rawValue.lowercased() }.sorted().joined(separator: ", ")
            reasons.append("It uses the equipment you selected (\(names)) plus bodyweight moves.")
        }

        return Recommendation(
            id: "rec-workout-main",
            kind: .workout,
            title: "\(title) · \(prefs.sessionMinutes) min",
            summary: "A balanced mix of \(picks.count) exercises across different muscle groups.",
            symbol: "figure.strengthtraining.traditional",
            minutes: prefs.sessionMinutes,
            exerciseIDs: picks.map { $0.id },
            reasons: reasons,
            approach: [
                "Start with a light warm-up of 3–5 minutes.",
                "Choose a load you can control for every repetition.",
                "Rest 45–90 seconds between sets.",
                "Stop an exercise if something hurts, and ask a qualified coach if you're unsure.",
            ]
        )
    }

    /// A short workout with three easy exercises.
    private static func quickWorkout(_ prefs: RecommendationPreferences, _ exercises: [Exercise]) -> Recommendation {
        let pool = eligible(prefs, exercises).filter { $0.muscleGroup == .core || $0.muscleGroup == .fullBody || $0.equipment == .bodyweight }
        let picks = Array(pool.prefix(3))

        return Recommendation(
            id: "rec-workout-quick",
            kind: .workout,
            title: "Quick Core & Movement · 15 min",
            summary: "A short bodyweight-friendly routine for busy days.",
            symbol: "timer",
            minutes: 15,
            exerciseIDs: picks.map { $0.id },
            reasons: [
                "Short sessions are easier to repeat, which helps build a habit.",
                "It only uses bodyweight-friendly exercises at your \(prefs.experience.title.lowercased()) level.",
                "It works as a backup for days when you can't fit in your usual \(prefs.sessionMinutes) minutes.",
            ],
            approach: [
                "Move at a steady, comfortable pace.",
                "Focus on controlled movements rather than speed.",
                "Finish with a minute of easy stretching.",
            ]
        )
    }

    // MARK: Wellness habits

    /// One habit suggestion for the chosen interest.
    private static func wellnessSuggestion(for interest: WellnessInterest, prefs: RecommendationPreferences) -> Recommendation {
        let (symbol, summary, approach): (String, String, [String]) = {
            switch interest {
            case .hydration:
                return ("drop.fill", "Spread your water through the day instead of catching up at night.",
                        ["Keep a bottle where you can see it.", "Have a glass with each meal.", "Log it in your Daily Wellness Check-In."])
            case .sleep:
                return ("moon.fill", "A steady bedtime routine can make it easier to wind down.",
                        ["Aim for a similar bedtime most nights.", "Put screens away a little before bed.", "Track how you feel in your check-in."])
            case .stress:
                return ("brain.head.profile", "A few minutes of slow breathing or a short walk can help you reset.",
                        ["Try 5 minutes of slow breathing.", "Step outside for a short walk.", "Note your mood in your check-in."])
            case .mobility:
                return ("figure.flexibility", "Light stretching after training helps you stay comfortable.",
                        ["Stretch gently for 5 minutes after a session.", "Move through a comfortable range only.", "Never push into pain."])
            case .nutritionHabits:
                return ("fork.knife", "Small, repeatable food habits beat big one-off changes.",
                        ["Add one fruit or vegetable to a meal.", "Plan tomorrow's lunch tonight.", "Log meals in Nutrition to see your pattern."])
            case .dailySteps:
                return ("figure.walk", "Short walks through the day add up.",
                        ["Take a 10-minute walk after a meal.", "Choose the stairs when you can.", "Add a walking goal in Wellness Goals."])
            }
        }()

        return Recommendation(
            id: "rec-wellness-\(interest.rawValue.lowercased().replacingOccurrences(of: " ", with: "-"))",
            kind: .wellness,
            title: interest.title,
            summary: summary,
            symbol: symbol,
            minutes: nil,
            exerciseIDs: [],
            reasons: [
                "You chose \"\(interest.title)\" as a wellness interest.",
                "This is general habit guidance for healthy adults. It isn't based on any health data.",
            ],
            approach: approach + ["This is general information, not medical advice."]
        )
    }
}

// MARK: - Mock assistant (no live AI service in the prototype)

/// Simple built-in answers, used when the real AI cannot be reached.
struct MockAssistantService: AssistantService {

    func generate(_ prompt: String) async -> String? { nil }

    private let medicalWords = ["diagnos", "medic", "pill", "prescri", "injur", "pain", "chest", "dizzy",
                                "faint", "pregnan", "disease", "symptom", "eating disorder", "depress", "suicid"]

    /// Looks for known words in the question and gives a fitting tip.
    func reply(to message: String, context: Recommendation?) async -> String {
        try? await Task.sleep(nanoseconds: 700_000_000)
        let text = message.lowercased()

        if medicalWords.contains(where: { text.contains($0) }) {
            return "I can't give medical advice. For anything about your health, please talk to a qualified professional. If this is an emergency, call your local emergency number (999 in Bahrain)."
        }
        if let context, text.contains("this") || text.contains("suggestion") || text.contains("why") {
            return "\"\(context.title)\" was suggested because of the preferences you saved: \(context.reasons.first ?? "your goal and experience level"). You can change those preferences any time, and nothing is added to your workout history unless you choose it."
        }
        if text.contains("water") || text.contains("hydrat") {
            return "A simple approach is to sip regularly through the day and have a glass with each meal. Your Daily Wellness Check-In can track how close you are to your water goal."
        }
        if text.contains("sleep") || text.contains("tired") {
            return "A steady bedtime and a calm wind-down routine can help. Try logging your sleep for a week in your check-in to see your pattern."
        }
        if text.contains("workout") || text.contains("exercise") || text.contains("train") {
            return "For most beginners, 2–3 short full-body sessions a week is a good start. Pick a load you can control, rest between sets, and build up slowly."
        }
        if text.contains("stress") || text.contains("mood") || text.contains("motivat") {
            return "Small steps help: a short walk, a few slow breaths, or a quick session with a friend. Your Social tab can help you find a challenge to do together."
        }
        return "I can share general, non-medical wellness tips about workouts, hydration, sleep and habits. What would you like to know more about?"
    }
}
