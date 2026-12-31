import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ NotificationStore — the in-app notification centre.                      │
// │ OWNER: Ali Hussain (Feature 12)                                          │
// │                                                                          │
// │ ANY feature can post a notification:                                     │
// │     notifications.add(AppNotification(kind: .challengeUpdate,            │
// │                       title: "…", body: "…", targetID: challenge.id))    │
// │ It is dropped automatically if the member turned that category off in    │
// │ Settings. Tapping it routes to the right screen (see Notifications view).│
// └──────────────────────────────────────────────────────────────────────────┘

/// Keeps the notifications inside the app.
@Observable
final class NotificationStore {
    private(set) var items: [AppNotification]

    /// Set by AppEnvironment so disabled categories are skipped.
    @ObservationIgnored var settings: SettingsStore?

    /// Online: sends the change to the database (AccountCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    private static let key = "notifications"

    /// Loads the saved notifications. Demo mode starts with sample ones.
    init() {
        if let saved = Persistence.load([AppNotification].self, key: Self.key) {
            items = saved
        } else {
            items = Persistence.usesDemoData ? NotificationStore.seed() : []
            Persistence.save(items, key: Self.key)
        }
    }

    var unreadCount: Int { items.filter { !$0.isRead }.count }

    var sorted: [AppNotification] { items.sorted { $0.date > $1.date } }

    /// Adds a notification, unless its kind is switched off or it is already there.
    func add(_ notification: AppNotification) {
        if let settings, !settings.isEnabled(notification.kind) { return }
        // Don't add the same badge / target twice.
        if items.contains(where: { $0.kind == notification.kind && $0.targetID == notification.targetID && notification.targetID != nil && $0.title == notification.title }) {
            return
        }
        items.append(notification)
        persist()
    }

    /// Marks one notification as read.
    func markRead(_ id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isRead = true
        persist()
    }

    /// "Mark All Read" — only touches notifications. A feedback message keeps its own read status.
    func markAllRead() {
        for index in items.indices { items[index].isRead = true }
        persist()
    }

    /// Saves on the device, then tells the cloud sync.
    private func persist() {
        Persistence.save(items, key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: [AppNotification]) { items = remote }

    // MARK: Seed (matches the design doc: training feedback, friend request, challenge update)

    /// Sample notifications for demo mode.
    private static func seed() -> [AppNotification] {
        let now = Date()
        return [
            AppNotification(id: "n-feedback", kind: .trainingFeedback,
                            title: "New training feedback",
                            body: "Coach Rana sent you feedback on your last session.",
                            date: now.addingTimeInterval(-1800), targetID: "fb-1"),
            AppNotification(id: "n-friend", kind: .friendRequest,
                            title: "Friend request",
                            body: "Yousif Ahmed wants to be your friend.",
                            date: now.addingTimeInterval(-3 * 3600), targetID: nil),
            AppNotification(id: "n-challenge", kind: .challengeUpdate,
                            title: "Challenge update",
                            body: "You moved up to 2nd place in the 7-Day Step Challenge.",
                            date: now.addingTimeInterval(-7 * 3600), targetID: "ch-1"),
        ]
    }
}
