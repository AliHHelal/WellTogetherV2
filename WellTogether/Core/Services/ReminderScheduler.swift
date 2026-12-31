import Foundation
import UserNotifications

/// Local reminders for wellness goals ("Reminder toggle" on Create Goal).
/// Fires once a day at 18:00 (the design says "6:00 PM") while the goal's reminder is on.
enum ReminderScheduler {
    static let reminderHour = 18

    /// "6:00 PM" — shown under the reminder toggles.
    static var reminderTimeText: String {
        let hour12 = reminderHour % 12 == 0 ? 12 : reminderHour % 12
        return "\(hour12):00 \(reminderHour < 12 ? "AM" : "PM")"
    }

    /// Adds, changes or removes the daily reminder of one goal.
    static func sync(goal: WellnessGoal) {
        let center = UNUserNotificationCenter.current()
        let identifier = "goal-reminder-\(goal.id)"

        guard goal.reminderEnabled else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            return
        }

        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "Wellness check-in"
            content.body = "Time to log your \(goal.name.lowercased()) for today."
            content.sound = .default

            var time = DateComponents()
            time.hour = reminderHour
            time.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)

            center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }
}


/// The workout reminder from Settings.
extension ReminderScheduler {
    /// Daily workout reminder (Settings → Workout reminders).
    static func syncWorkoutReminder(enabled: Bool) {
        let center = UNUserNotificationCenter.current()
        let identifier = "workout-reminder"

        guard enabled else {
            center.removePendingNotificationRequests(withIdentifiers: [identifier])
            return
        }

        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "Workout time"
            content.body = "A short session today keeps your streak going."
            content.sound = .default

            var time = DateComponents()
            time.hour = reminderHour
            time.minute = 0
            let trigger = UNCalendarNotificationTrigger(dateMatching: time, repeats: true)
            center.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
        }
    }
}
