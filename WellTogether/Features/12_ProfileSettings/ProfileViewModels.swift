import SwiftUI
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Profile, Settings and Analytics.                         │
// │ OWNER: Ali Hussain (Feature 12)                                          │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Edit Profile

/// Edits a COPY of the profile. Nothing is committed until "Save Changes".
@MainActor
@Observable
final class EditProfileViewModel {
    var draft: UserProfile
    private var original: UserProfile
    private(set) var showErrors = false

    /// Keeps a copy of the profile, to see if something changed.
    init(profile: UserProfile) {
        self.draft = profile
        self.original = profile
    }

    var hasChanges: Bool { draft != original }

    /// The message under the name field.
    var nameError: String? {
        guard showErrors else { return nil }
        return draft.displayName.trimmingCharacters(in: .whitespaces).isEmpty ? "Display name is required." : nil
    }

    /// The message under the username field.
    var usernameError: String? {
        guard showErrors else { return nil }
        let name = draft.username.replacingOccurrences(of: "@", with: "")
        if name.isEmpty { return nil }   // empty = derived from the display name
        let allowed = name.range(of: "^[A-Za-z0-9_.]{3,20}$", options: .regularExpression) != nil
        return allowed ? nil : "Use 3–20 letters, numbers, dots or underscores."
    }

    /// True when the profile can be saved.
    var isValid: Bool {
        let nameOK = !draft.displayName.trimmingCharacters(in: .whitespaces).isEmpty
        let name = draft.username.replacingOccurrences(of: "@", with: "")
        let userOK = name.isEmpty || name.range(of: "^[A-Za-z0-9_.]{3,20}$", options: .regularExpression) != nil
        return nameOK && userOK && draft.weeklyTarget >= 1
    }

    /// Called after a photo upload succeeds, so "Save Changes" doesn't overwrite the new photo.
    func applyUploadedAvatar(_ url: URL) {
        draft.avatarURL = url
        draft.avatarSymbol = nil
        // The photo is already saved, so it doesn't count as an unsaved change.
        original.avatarURL = url
        original.avatarSymbol = nil
    }

    /// Chooses a symbol. It replaces the photo.
    func chooseSymbol(_ symbol: String?) {
        draft.avatarSymbol = symbol
        draft.avatarURL = nil
    }

    /// Validates and saves. Returns true when saved.
    @discardableResult
    func save(into store: ProfileStore) -> Bool {
        showErrors = true
        guard isValid else { return false }
        var updated = draft
        updated.displayName = draft.displayName.trimmingCharacters(in: .whitespaces)
        updated.username = draft.username.replacingOccurrences(of: "@", with: "").trimmingCharacters(in: .whitespaces)
        updated.bio = draft.bio.trimmingCharacters(in: .whitespacesAndNewlines)
        store.save(updated)
        store.justSaved = true
        return true
    }
}

// MARK: - Settings

/// The Settings form.
@MainActor
@Observable
final class SettingsViewModel {
    var draft: AppSettings
    private let original: AppSettings

    /// Keeps a copy of the settings, to see if something changed.
    init(settings: AppSettings) {
        self.draft = settings
        self.original = settings
    }

    var hasChanges: Bool { draft != original }

    /// One "Metric | Imperial" switch sets both units (ml + kg, or fl oz + lb).
    var isImperial: Bool {
        get { draft.volumeUnit == .flOz && draft.weightUnit == .lb }
        set {
            draft.volumeUnit = newValue ? .flOz : .ml
            draft.weightUnit = newValue ? .lb : .kg
        }
    }

    /// Saves the settings and updates the workout reminder.
    func save(into store: SettingsStore) {
        store.save(draft)
        ReminderScheduler.syncWorkoutReminder(enabled: draft.notifyWorkoutReminders)
    }
}

// MARK: - Progress Analytics

/// The periods on the analytics screen.
enum AnalyticsPeriod: Hashable, CaseIterable {
    case week, month, year

    /// The text on the filter.
    var label: String {
        switch self {
        case .week: return "Week"
        case .month: return "Month"
        case .year: return "Year"
        }
    }

    /// The length of the period.
    var days: Int {
        switch self {
        case .week: return 7
        case .month: return 30
        case .year: return 365
        }
    }

    /// The period inside a sentence.
    var phrase: String {
        switch self {
        case .week: return "this week"
        case .month: return "this month"
        case .year: return "this year"
        }
    }

    /// How many weekly targets fit in the period (7 days → 1, 30 days → 4, 365 days → 52).
    var weeks: Int { max(1, Int((Double(days) / 7).rounded())) }
}

/// Private cross-feature numbers for one period. Only reads — it never changes any store.
struct AnalyticsSnapshot {
    var workoutsDone: Int
    var workoutsTarget: Int
    var avgCalories: Double?
    var calorieTarget: Double
    var avgWaterML: Double?
    var waterTargetML: Double
    var avgSleepHours: Double?
    var sleepTargetHours: Double

    @MainActor
    init(period: AnalyticsPeriod,
         workouts: WorkoutStore, nutrition: NutritionStore, wellness: WellnessStore, profile: UserProfile) {
        let days = period.days
        workoutsDone = workouts.sessions(inLast: days).count
        workoutsTarget = profile.weeklyTarget * period.weeks

        // Average over the days that actually have data, so a quiet day isn't counted as zero.
        let start = Date().startOfDay.daysAgo(days - 1)
        let dayList = (0..<days).map { Date().startOfDay.daysAgo($0) }
        let calories = dayList.compactMap { day -> Double? in
            nutrition.entries(on: day).isEmpty ? nil : nutrition.totals(on: day).calories
        }
        avgCalories = calories.isEmpty ? nil : calories.reduce(0, +) / Double(calories.count)
        calorieTarget = nutrition.targets.calories

        let checkIns = wellness.checkIns.values.filter { $0.date >= start }
        let water = checkIns.map(\.waterML).filter { $0 > 0 }
        avgWaterML = water.isEmpty ? nil : water.reduce(0, +) / Double(water.count)
        waterTargetML = wellness.waterGoal?.dailyTarget ?? 2000

        let sleep = checkIns.map(\.sleepHours).filter { $0 > 0 }
        avgSleepHours = sleep.isEmpty ? nil : sleep.reduce(0, +) / Double(sleep.count)
        sleepTargetHours = wellness.sleepGoal?.dailyTarget ?? 8
    }

    /// How much of the target is done, from 0 to 1.
    private func fraction(_ value: Double?, _ target: Double) -> Double {
        guard let value, target > 0 else { return 0 }
        return min(1, value / target)
    }

    var workoutsFraction: Double { workoutsTarget > 0 ? min(1, Double(workoutsDone) / Double(workoutsTarget)) : 0 }
    var caloriesFraction: Double { fraction(avgCalories, calorieTarget) }
    var waterFraction: Double { fraction(avgWaterML, waterTargetML) }
    var sleepFraction: Double { fraction(avgSleepHours, sleepTargetHours) }
}

// MARK: - Notification routing

extension AppNotification {
    /// The screen this notification opens (design doc page 77).
    var destination: Route? {
        switch kind {
        case .trainingFeedback:
            return targetID.map { Route.feedback(.details(feedbackID: $0)) } ?? Route.feedback(.inbox)
        case .friendRequest:
            return Route.shared(.friendRequests)
        case .challengeUpdate:
            return targetID.map { Route.challenges(.details(challengeID: $0)) } ?? Route.challenges(.dashboard)
        case .groupActivity:
            return targetID.map { Route.community(.groupDetails(groupID: $0)) } ?? Route.community(.discovery)
        case .badgeEarned:
            return targetID.map { Route.achievements(.badgeDetails(badgeID: $0)) } ?? Route.achievements(.dashboard)
        case .postActivity:
            return targetID.map { Route.social(.postDetails(postID: $0)) }
        case .planUpdate:
            return targetID == nil ? Route.nutrition(.dashboard) : Route.workout(.dashboard)
        case .accountNotice:
            return nil   // the message says everything; there is no screen to open
        }
    }
}

/// The look of each kind of notification.
extension NotificationKind {
    /// The colour of each kind.
    var tint: Color {
        switch self {
        case .trainingFeedback: return WTColor.violet
        case .friendRequest: return WTColor.blue
        case .challengeUpdate: return WTColor.orange
        case .groupActivity: return WTColor.blue
        case .badgeEarned: return WTColor.lime
        case .postActivity: return WTColor.blue
        case .planUpdate: return WTColor.violet
        case .accountNotice: return WTColor.warning
        }
    }
}

// MARK: - Initial colours for people avatars (same person → same colour)

/// Gives a person without a photo a colour.
enum PersonTint {
    /// The same person always gets the same colour.
    static func color(for id: String) -> Color {
        let palette = [WTColor.blue, WTColor.lime, WTColor.orange, WTColor.violet]
        let sum = id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }
}
