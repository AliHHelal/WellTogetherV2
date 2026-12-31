import SwiftUI

// Edit Workout — Workout Tracking (Sprint 4)
// OWNER: Amjad Hussain
// Fixes a saved session. Nothing changes until Save.

/// The screen for correcting a saved workout.
struct EditWorkoutView: View {
    let sessionID: String

    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(AppEnvironment.self) private var env
    @Environment(Router.self) private var router
    @State private var vm = EditWorkoutViewModel()

    var body: some View {
        WTScreen(title: "Edit Workout") {
            if let session = vm.draft {
                if let error = vm.error { InlineMessage(text: error, kind: .error) }

                WTTextField(title: "Name",
                            text: Binding(get: { vm.draft?.name ?? "" }, set: { vm.draft?.name = $0 }),
                            prompt: "Workout name")
                FormRow(title: "Date") {
                    DatePicker("Date",
                               selection: Binding(get: { vm.draft?.date ?? Date() }, set: { vm.draft?.date = $0 }),
                               in: ...Date(), displayedComponents: .date)
                        .labelsHidden()
                        .tint(WTColor.orange)
                }
                WTTextField(title: "Duration (minutes)", text: $vm.durationText, prompt: "30", keyboard: .numberPad)

                ForEach(session.exercises) { logged in
                    WTCard {
                        VStack(alignment: .leading, spacing: WTSpace.s) {
                            Text(workouts.exercise(id: logged.exerciseID)?.name ?? "Exercise")
                                .font(.headline).foregroundStyle(WTColor.textPrimary)
                            ForEach(Array(logged.sets.enumerated()), id: \.element.id) { index, set in
                                ActiveSetRow(number: index + 1, set: set, unit: settings.weightUnit,
                                             onLoadChange: { vm.updateLoad(setID: set.id, text: $0, unit: settings.weightUnit) },
                                             onRepsChange: { vm.updateReps(setID: set.id, text: $0) },
                                             onToggle: { vm.toggle(setID: set.id) })
                            }
                        }
                    }
                }
                Text("Only ticked sets count toward totals and best lifts.")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)

                WTTextArea(title: "Private note",
                           text: Binding(get: { vm.draft?.note ?? "" }, set: { vm.draft?.note = $0 }),
                           prompt: "How did the session feel?")
            } else {
                EmptyStateView(systemImage: "dumbbell", title: "Workout not found", message: "It may have been deleted.")
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Changes", isEnabled: vm.draft != nil) {
                    if vm.save(into: workouts) {
                        env.refreshBadges()
                        router.confirm("Workout updated")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel") { router.pop() }
            }
        }
        .wtBackPill("Workout Summary")
        .onAppear { vm.load(sessionID: sessionID, from: workouts) }
    }
}
