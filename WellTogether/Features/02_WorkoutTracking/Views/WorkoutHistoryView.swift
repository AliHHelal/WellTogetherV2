import SwiftUI

// Workout History — Feature 2
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 29):
//   A list of saved sessions with date filtering. Selecting a session opens
//   its saved summary.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Workout Dashboard → Workout Dashboard.
//   • Date range filter — Filters sessions in place; custom dates reveal start
//     and end inputs.
//   • Weekly total card — Shows sessions, minutes and volume for the selected
//     period.
//   • Session rows — Open a saved session in read-only mode → Workout Summary
//     (saved session).
//   • Progress Analytics button — Opens cross-feature analytics → Progress
//     Analytics.
//   • Start Another Workout — Begins a new session → Exercise Library.

/// The screen with all saved workouts.
struct WorkoutHistoryView: View {
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var vm = WorkoutHistoryViewModel()

    private var filtered: [WorkoutSession] { vm.filteredSessions(from: workouts) }
    private var totalMinutes: Int { filtered.reduce(0) { $0 + $1.durationMinutes } }
    private var totalVolume: Double { filtered.reduce(0) { $0 + $1.volumeKg } }

    var body: some View {
        WTScreen(title: "Workout History", subtitle: "Saved training sessions") {
            FilterChips(options: WorkoutHistoryViewModel.Period.allCases, selection: $vm.selectedPeriod) {
                $0.rawValue
            }

            if vm.selectedPeriod == .custom {
                WTCard {
                    DatePicker("From", selection: $vm.customStart, displayedComponents: .date)
                    DatePicker("To", selection: $vm.customEnd, displayedComponents: .date)
                }
            }

            WTCard(tint: WTColor.lime.opacity(0.06)) {
                HStack {
                    StatBlock(label: "Sessions", value: "\(filtered.count)", tint: WTColor.limeText)
                    Spacer()
                    StatBlock(label: "Minutes", value: "\(totalMinutes)")
                    Spacer()
                    StatBlock(label: "Volume", value: settings.weightText(totalVolume), tint: WTColor.orangeText)
                }
            }

            if filtered.isEmpty {
                EmptyStateView(
                    systemImage: "calendar.badge.exclamationmark",
                    title: "No sessions in this period",
                    message: "Try expanding your date filter or log a new workout."
                )
            } else {
                VStack(spacing: WTSpace.s) {
                    ForEach(filtered) { session in
                        NavRow(
                            systemImage: "dumbbell.fill",
                            tint: WTColor.orange,
                            title: session.name,
                            subtitle: "\(session.date.mediumDate) · \(session.durationMinutes) min · \(settings.weightText(session.volumeKg))",
                            badge: "\(session.totalSets) sets"
                        ) {
                            router.push(.workout(.workoutSummary(sessionID: session.id)))
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Start Another Workout", systemImage: "plus") {
                    router.push(.workout(.exerciseLibrary))
                }
                SecondaryButton(title: "Progress Analytics", systemImage: "chart.line.uptrend.xyaxis") {
                    router.push(.shared(.progressAnalytics))
                }
            }
        }
        .wtBackPill("Workout")
    }
}
