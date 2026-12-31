import SwiftUI

// Notifications — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Notifications" (24:4286) and "(all read)" (24:4379) · design document page 77.
//
// Unread notifications that route to the relevant feature. Marking all as read does not change a
// feedback message's own read status.

/// The filters above the list.
private enum NotificationFilter: Hashable, CaseIterable {
    case all, unread

    var label: String { self == .all ? "All" : "Unread" }
}

/// The screen with all notifications.
struct NotificationsView: View {
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @State private var filter: NotificationFilter = .all

    var body: some View {
        let items = notifications.sorted.filter { filter == .all || !$0.isRead }

        WTScreen(title: "Notifications") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: NotificationFilter.allCases, selection: $filter) { $0.label }

                if notifications.unreadCount == 0 && !notifications.items.isEmpty {
                    InlineMessage(text: "You're all caught up.", kind: .success)
                }

                if items.isEmpty {
                    EmptyStateView(systemImage: "bell.slash",
                                   title: filter == .unread ? "Nothing unread" : "No notifications yet",
                                   message: "Updates from coaches, friends, challenges and badges show up here.")
                }

                ForEach(items) { item in
                    NotificationRow(item: item) { open(item) }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Mark All Read", isEnabled: notifications.unreadCount > 0) {
                    notifications.markAllRead()
                }
                SecondaryButton(title: "Notification Settings") { router.push(.shared(.settings)) }
            }
        }
        .wtBackPill("Home Dashboard")
    }

    /// Marks the notification as read and opens its screen.
    private func open(_ item: AppNotification) {
        notifications.markRead(item.id)
        if let route = item.destination { router.push(route) }
    }
}

/// One notification in the list.
private struct NotificationRow: View {
    let item: AppNotification
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            WTCard(padding: 14) {
                HStack(spacing: 12) {
                    IconTile(systemName: item.kind.symbol, tint: item.kind.tint)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(item.title)
                            .font(.body.weight(item.isRead ? .regular : .semibold))
                            .foregroundStyle(WTColor.textPrimary)
                        Text("\(item.body) · \(item.date.relativeText)")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 8)
                    if !item.isRead {
                        Circle().fill(WTColor.orange).frame(width: 10, height: 10)
                            .accessibilityHidden(true)
                    }
                }
            }
            .opacity(item.isRead ? 0.8 : 1)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.isRead ? "" : "Unread. ")\(item.title). \(item.body)")
    }
}
