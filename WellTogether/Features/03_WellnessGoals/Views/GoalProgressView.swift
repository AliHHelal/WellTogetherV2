import SwiftUI

// Goal Progress — Feature 3 · OWNER: Amjad Hussain
// Design: Figma "Goal Progress" (14:1062), "(sleep)" (14:1201), "(edit)" (14:1349) · design document page 33.
//
// Hydration detail with today's completion bar, recent history and an in-place edit state.
// The sleep goal (and any custom goal) uses the same structure with its own units.

/// The screen of one goal.
struct GoalProgressView: View {
    let goalID: String

    @Environment(WellnessStore.self) private var wellness
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var viewModel = GoalProgressViewModel()
    @State private var showDeleteConfirm = false

    var body: some View {
        Group {
            if let goal = wellness.goal(id: goalID) {
                content(for: goal)
            } else {
                WTScreen(title: "Goal") {
                    EmptyStateView(systemImage: "target", title: "Goal not found",
                                   message: "It may have been removed.")
                }
            }
        }
        .overlay { deleteDialog }
        .wtBackPill("Goals Dashboard")
    }

    /// Today's progress, the history and the buttons.
    @ViewBuilder
    private func content(for goal: WellnessGoal) -> some View {
        @Bindable var vm = viewModel
        let today = Date()
        let value = wellness.value(for: goal, on: today)
        let remaining = max(0, goal.dailyTarget - value)
        let records = wellness.history(for: goal, days: vm.periodDays)
        let consistency = wellness.weeklyConsistency(for: goal)

        WTScreen(title: screenTitle(goal)) {
            VStack(alignment: .leading, spacing: WTSpace.m) {

                // Goal header + today's progress
                WTCard {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text(vm.isEditing ? goal.targetText(settings: settings)
                                              : "Daily target \(goal.targetText(settings: settings))")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(WTColor.textPrimary)
                            Spacer(minLength: 8)
                            StatusPill(text: "Started \(goal.startDate.dayMonth)", tint: WTColor.blue)
                        }
                        HStack(spacing: 18) {
                            RingProgress(fraction: wellness.fraction(for: goal, on: today),
                                         label: Format.percent(wellness.fraction(for: goal, on: today)),
                                         tint: WTColor.lime, size: 84, lineWidth: 10)
                            VStack(alignment: .leading, spacing: 2) {
                                SectionLabel("Today progress")
                                Text(goal.valueText(value, settings: settings))
                                    .font(.system(size: 26, weight: .black)).fontWidth(.condensed)
                                    .foregroundStyle(WTColor.textPrimary)
                                Text(remaining > 0 ? "\(goal.valueText(remaining, settings: settings)) remaining" : "Target reached today")
                                    .wtSecondaryText()
                            }
                            Spacer(minLength: 0)
                        }
                    }
                }

                if goal.isPaused {
                    InlineMessage(text: "This goal is paused. It doesn't count today, and paused days never break your streak.", kind: .info)
                }

                WTCard {
                    HStack {
                        StatBlock(label: "Current streak", value: "\(wellness.currentStreak(for: goal))", unit: "days", tint: WTColor.limeText)
                        Spacer()
                        StatBlock(label: "Best streak", value: "\(wellness.bestStreak(for: goal))", unit: "days")
                    }
                }

                FilterChips(options: [7, 14, 30], selection: $vm.periodDays) { "\($0) days" }

                if vm.isEditing {
                    editCard(goal: goal)
                } else {
                    historyCard(goal: goal, records: records, consistency: consistency)
                    SecondaryButton(title: goal.isPaused ? "Resume Goal" : "Pause Goal",
                                    systemImage: goal.isPaused ? "play.fill" : "pause.fill") {
                        withAnimation(.snappy) { wellness.setPaused(!goal.isPaused, goalID: goal.id) }
                    }
                    if !goal.isBuiltIn {
                        DestructiveButton(title: "Delete Goal", systemImage: "trash") { showDeleteConfirm = true }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !vm.isEditing {
                WTBottomBar {
                    PrimaryButton(title: "Update Today's Check-In", isEnabled: !goal.isPaused) { router.push(.wellness(.dailyCheckIn)) }
                    SecondaryButton(title: "Edit Goal Target") {
                        withAnimation(.snappy) { vm.beginEdit(goal: goal, settings: settings) }
                    }
                }
            }
        }
    }

    /// The question shown before a goal is deleted.
    @ViewBuilder
    private var deleteDialog: some View {
        if showDeleteConfirm, let goal = wellness.goal(id: goalID) {
            WTConfirmDialog(title: "Delete goal?",
                            message: "\(goal.name) and its history will be removed. This can't be undone. Pause it instead if you want to come back to it.",
                            confirmTitle: "Delete",
                            onConfirm: {
                                showDeleteConfirm = false
                                router.pop()
                                wellness.deleteGoal(id: goal.id)
                                router.confirm("Goal deleted")
                            },
                            onCancel: { showDeleteConfirm = false })
        }
    }

    /// The title at the top of the screen.
    private func screenTitle(_ goal: WellnessGoal) -> String {
        switch goal.category {
        case .water: return "Hydration Goal"
        case .sleep: return "Sleep Goal"
        default: return goal.name
        }
    }

    // MARK: History

    /// The progress of each past day.
    private func historyCard(goal: WellnessGoal, records: [GoalDayRecord], consistency: (met: Int, days: Int)) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 10) {
                SectionLabel("Daily completion")
                if records.isEmpty {
                    Text("History starts on \(goal.startDate.shortDay).").wtSecondaryText()
                } else {
                    ForEach(records) { record in
                        HStack {
                            Text(record.date.compactDay).font(.body).foregroundStyle(WTColor.textPrimary)
                            Spacer(minLength: 8)
                            Text(goal.valueText(record.value, settings: settings))
                                .font(.body).foregroundStyle(WTColor.textSecondary)
                            Image(systemName: record.met ? "checkmark" : "minus")
                                .font(.footnote.weight(.bold))
                                .foregroundStyle(record.met ? WTColor.success : WTColor.textMuted)
                                .frame(width: 18)
                        }
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(record.date.compactDay), \(goal.valueText(record.value, settings: settings)), \(record.met ? "target met" : "target not met")")
                    }
                    WTDivider()
                    HStack {
                        Text("Weekly consistency").font(.body.weight(.medium)).foregroundStyle(WTColor.textPrimary)
                        Spacer()
                        Text("\(consistency.met) of \(consistency.days) days")
                            .font(.body.weight(.semibold)).foregroundStyle(WTColor.limeText)
                    }
                }
            }
        }
    }

    // MARK: Edit state

    /// The form for a new target and the reminder.
    private func editCard(goal: WellnessGoal) -> some View {
        @Bindable var vm = viewModel
        let unitLabel = goal.category == .water ? settings.volumeUnit.label : goal.category == .sleep ? "hours" : goal.unit
        return WTCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionLabel("Edit goal target")
                WTTextField(title: "Daily target (\(unitLabel))", text: $vm.targetText, prompt: "0",
                            keyboard: .decimalPad, error: vm.targetError)
                ToggleRow(title: "Daily reminder", subtitle: "Local notification at \(ReminderScheduler.reminderTimeText)",
                          isOn: $vm.reminderEnabled)
                PrimaryButton(title: "Save Target") {
                    withAnimation(.snappy) { _ = vm.commit(goal: goal, wellness: wellness, settings: settings) }
                }
                LinkButton(title: "Cancel") { withAnimation(.snappy) { vm.cancelEdit() } }
            }
        }
    }
}
