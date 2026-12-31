import SwiftUI

// Home Dashboard — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Home Dashboard" (24:3710) · design document page 73.
//
// The member landing screen. Compact shortcuts reach every feature beyond the five fixed tabs.

/// The first screen after login.
struct HomeDashboardView: View {
    @Environment(ProfileStore.self) private var profile
    @Environment(NotificationStore.self) private var notifications
    @Environment(WorkoutStore.self) private var workouts
    @Environment(WellnessStore.self) private var wellness
    @Environment(NutritionStore.self) private var nutrition
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router

    /// One button of the shortcut grid.
    private struct Shortcut: Identifiable {
        let id: String
        let title: String
        let symbol: String
        let tint: Color
        let action: () -> Void
    }

    /// The shortcuts and where they lead.
    private var shortcuts: [Shortcut] {
        [
            Shortcut(id: "workouts", title: "Workouts", symbol: "dumbbell.fill", tint: WTColor.orange) { router.openTab(.workout) },
            Shortcut(id: "goals", title: "Goals", symbol: "scope", tint: WTColor.blue) { router.push(.wellness(.goalsDashboard)) },
            Shortcut(id: "nutrition", title: "Nutrition", symbol: "apple.logo", tint: WTColor.lime) { router.openTab(.nutrition) },
            Shortcut(id: "challenges", title: "Challenges", symbol: "trophy.fill", tint: WTColor.orange) { router.push(.challenges(.dashboard)) },
            Shortcut(id: "groups", title: "Groups", symbol: "person.2.fill", tint: WTColor.blue) { router.push(.community(.discovery)) },
            Shortcut(id: "social", title: "Social", symbol: "bubble.left.fill", tint: WTColor.blue) { router.openTab(.social) },
            Shortcut(id: "badges", title: "Badges", symbol: "medal.fill", tint: WTColor.lime) { router.push(.achievements(.dashboard)) },
            Shortcut(id: "foryou", title: "For You", symbol: "sparkles", tint: WTColor.violet) { router.push(.recommendations(.dashboard)) },
            Shortcut(id: "feedback", title: "Coach Feedback", symbol: "text.bubble.fill", tint: WTColor.violet) { router.push(.feedback(.inbox)) },
            Shortcut(id: "profile", title: "Profile", symbol: "person.fill", tint: WTColor.orange) { router.openTab(.profile) },
        ]
    }

    var body: some View {
        let firstName = profile.profile.displayName.split(separator: " ").first.map(String.init) ?? "there"

        WTScreen(title: "Hello, \(firstName)", subtitle: "Ready for today?") {
            notificationBell
        } content: {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if notifications.unreadCount > 0 {
                    unreadBanner
                }

                glanceCard

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(shortcuts) { shortcut in
                        Button(action: shortcut.action) {
                            VStack(alignment: .leading, spacing: 16) {
                                IconTile(systemName: shortcut.symbol, tint: shortcut.tint, size: 44)
                                Text(shortcut.title)
                                    .font(.body.weight(.medium))
                                    .foregroundStyle(WTColor.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .wtGlass()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(shortcut.title)
                    }
                }
            }
        }
    }

    // MARK: Pieces

    /// The bell with the number of new notifications.
    private var notificationBell: some View {
        Button {
            router.push(.shared(.notifications))
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: notifications.unreadCount > 0 ? "bell.badge.fill" : "bell.fill")
                    .font(.title3)
                    .foregroundStyle(WTColor.orangeText)
                    .frame(width: 48, height: 48)
                    .wtGlass(radius: 24)
                if notifications.unreadCount > 0 {
                    Text("\(min(notifications.unreadCount, 99))")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(WTColor.onAccent)
                        .padding(.horizontal, 5)
                        .frame(minWidth: 18, minHeight: 18)
                        .background(WTColor.orange, in: Capsule())
                        .offset(x: 4, y: -4)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Notifications, \(notifications.unreadCount) unread")
    }

    /// The bar that opens the new notifications.
    private var unreadBanner: some View {
        Button {
            router.push(.shared(.notifications))
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "bell.fill").font(.footnote)
                Text("\(notifications.unreadCount) unread \(notifications.unreadCount == 1 ? "notification" : "notifications")")
                    .font(.subheadline.weight(.medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(WTColor.orangeText)
            .padding(.horizontal, 14)
            .frame(minHeight: 40)
            .background(WTColor.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    /// Today's workout minutes, water and calories.
    private var glanceCard: some View {
        let todayMinutes = workouts.sessions
            .filter { $0.date.isSameDay(as: Date()) }
            .reduce(0) { $0 + $1.durationMinutes }
        let water = wellness.todayWaterML
        let waterIsML = settings.volumeUnit == .ml

        return WTCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("Today at a glance")
                HStack(alignment: .top, spacing: 16) {
                    StatBlock(label: "Workout", value: "\(todayMinutes)", unit: "min", tint: WTColor.limeText)
                    Spacer(minLength: 0)
                    StatBlock(label: "Water",
                              value: waterIsML ? Format.number(water / 1000, decimals: 1)
                                               : Format.number(settings.volumeValue(water), decimals: 1),
                              unit: waterIsML ? "L" : "fl oz", tint: WTColor.blue)
                    Spacer(minLength: 0)
                    StatBlock(label: "Calories", value: Format.number(nutrition.todayCalories))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
