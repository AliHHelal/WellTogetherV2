import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ ActivityStore — steps and active minutes per day, typed in by the member.│
// │ SHARED (Sprint 4). Who uses it:                                          │
// │  • Workout Tracking (Amjad)      — the entry form and daily card         │
// │  • Challenges & Badges (Hussain) — step challenges, step badge           │
// │  • Analytics and AI summary (Ali)                                        │
// │ Starts empty on purpose: no made-up steps.                               │
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the steps and active minutes of each day.
@Observable
final class ActivityStore {
    static let maxSteps = 100_000
    static let maxActiveMinutes = 1_440   // one day

    private(set) var days: [String: ActivityDay]   // key = Date.dayKey

    /// Online: sends the change to the database (WorkoutCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "activity.days"

    init() {
        days = Persistence.load([String: ActivityDay].self, key: Self.key) ?? [:]
    }

    func day(_ date: Date) -> ActivityDay {
        days[date.dayKey] ?? ActivityDay(date: date.startOfDay)
    }

    /// Oldest first, one item per day; days without an entry are 0.
    func history(days count: Int) -> [ActivityDay] {
        let today = Date().startOfDay
        return (0..<max(count, 0)).reversed().map { day(today.daysAgo($0)) }
    }

    func totalSteps(from start: Date, to end: Date) -> Int {
        days.values.filter { $0.date >= start.startOfDay && $0.date <= end }.reduce(0) { $0 + $1.steps }
    }

    func totalActiveMinutes(from start: Date, to end: Date) -> Int {
        days.values.filter { $0.date >= start.startOfDay && $0.date <= end }.reduce(0) { $0 + $1.activeMinutes }
    }

    /// The most steps in one day (0 when nothing is logged).
    var bestDaySteps: Int { days.values.map(\.steps).max() ?? 0 }

    static func isValid(steps: Int, activeMinutes: Int) -> Bool {
        (0...maxSteps).contains(steps) && (0...maxActiveMinutes).contains(activeMinutes)
    }

    /// Replaces the entry for a day. Returns false for a future day or numbers outside the limits.
    @discardableResult
    func save(steps: Int, activeMinutes: Int, on date: Date = Date()) -> Bool {
        guard Self.isValid(steps: steps, activeMinutes: activeMinutes),
              date.startOfDay <= Date().startOfDay else { return false }
        days[date.dayKey] = ActivityDay(date: date.startOfDay, steps: steps, activeMinutes: activeMinutes)
        persist()
        return true
    }

    /// Deletes the entry of one day.
    func remove(on date: Date) {
        days[date.dayKey] = nil
        persist()
    }

    /// Saves on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(days, key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: [String: ActivityDay]) { days = remote }
}
