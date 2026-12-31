import SwiftUI

// Daily Wellness Check-In — Feature 3 · OWNER: Amjad Hussain
// Design: Figma "Daily Wellness Check-In" (14:922) · design document page 32.
//
// A dated entry for water, previous-night sleep and a plain-language mood.
// Saving updates the matching goal progress. State and validation live in `DailyCheckInViewModel`.

/// The screen for today's water, sleep, mood and own goals.
struct DailyCheckInView: View {
    @Environment(WellnessStore.self) private var wellness
    @Environment(SettingsStore.self) private var settings
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var viewModel = DailyCheckInViewModel()

    var body: some View {
        @Bindable var vm = viewModel
        let waterGoal = wellness.waterGoal
        let sleepGoal = wellness.sleepGoal

        WTScreen(title: "Daily Check-In",
                 subtitle: "\(vm.date.shortDay) · Your entries stay private.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTTextField(title: waterTitle(waterGoal), text: $vm.waterText,
                            prompt: "0", keyboard: .decimalPad,
                            error: vm.waterError(settings: settings))

                HStack(spacing: 10) {
                    ForEach(settings.volumeUnit.quickAdds, id: \.self) { amount in
                        SelectableChip(title: "+\(Format.number(amount)) \(settings.volumeUnit.label)", isSelected: false) {
                            vm.addWater(amount, settings: settings)
                        }
                    }
                }

                WTTextField(title: sleepTitle(sleepGoal), text: $vm.sleepText,
                            prompt: "0", keyboard: .decimalPad, error: vm.sleepError)

                ForEach(wellness.customGoals.filter { $0.startDate.startOfDay <= vm.date && !$0.isPaused }) { goal in
                    WTTextField(
                        title: "\(goal.name) (target \(goal.targetText(settings: settings)))",
                        text: Binding(
                            get: { vm.customTexts[goal.id] ?? "" },
                            set: { vm.customTexts[goal.id] = $0 }),
                        prompt: "0", keyboard: .decimalPad, error: vm.customError(for: goal.id))
                }

                SectionLabel("How are you feeling?").padding(.top, WTSpace.xs)
                FlowLayout(spacing: 8) {
                    ForEach(Mood.allCases) { mood in
                        SelectableChip(title: mood.title, isSelected: vm.mood == mood) {
                            vm.mood = (vm.mood == mood) ? nil : mood
                        }
                    }
                }

                WTTextArea(title: "Note (optional, private)", text: $vm.note,
                           prompt: "Add a note for yourself…", lines: 2...5)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Check-In") {
                    if vm.save(into: wellness, settings: settings) {
                        env.refreshBadges()
                        router.confirm("Check-in saved")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel") { router.pop() }
            }
        }
        .wtBackPill("Goals Dashboard")
        .task { vm.load(wellness: wellness, settings: settings) }
    }

    /// The label of the water field, with the target when there is one.
    private func waterTitle(_ goal: WellnessGoal?) -> String {
        guard let goal else { return "Water consumed" }
        return "Water consumed (target \(settings.volumeText(goal.dailyTarget)))"
    }

    /// The label of the sleep field, with the target when there is one.
    private func sleepTitle(_ goal: WellnessGoal?) -> String {
        guard let goal else { return "Sleep last night" }
        return "Sleep last night (target \(Format.number(goal.dailyTarget, decimals: 1)) hours)"
    }
}
