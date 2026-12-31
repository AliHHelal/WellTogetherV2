import SwiftUI

// Create / Edit Routine — Workout Tracking (Sprint 4)
// OWNER: Amjad Hussain

/// The screen for creating or editing a routine.
struct RoutineEditorView: View {
    let routineID: String?

    @Environment(PlanStore.self) private var plans
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var vm = RoutineEditorViewModel()
    @State private var showLeaveConfirm = false
    @State private var showPicker = false

    var body: some View {
        WTScreen(title: routineID == nil ? "Create Routine" : "Edit Routine") {
            WTTextField(title: "Routine name", text: $vm.name, prompt: "Upper body", error: vm.nameError)

            VStack(alignment: .leading, spacing: WTSpace.s) {
                SectionLabel("Exercises")
                if let error = vm.listError { InlineMessage(text: error, kind: .error) }
                if vm.items.isEmpty {
                    EmptyStateView(systemImage: "dumbbell", title: "No exercises yet",
                                   message: "Add built-in exercises or search online.")
                }
                ForEach(vm.items) { item in row(item) }
                SecondaryButton(title: "Add Exercises", systemImage: "plus") { showPicker = true }
            }

            WTTextArea(title: "Note (optional)", text: $vm.note, prompt: "Rest 60 seconds between sets", lines: 2...4)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Routine") {
                    if vm.save(into: plans, workouts: workouts, unit: settings.weightUnit) {
                        router.confirm("Routine saved")
                        router.pop()
                    }
                }
                LinkButton(title: "Cancel", action: leave)
            }
        }
        .overlay {
            if showLeaveConfirm {
                WTConfirmDialog(title: "Discard changes?", message: "This routine hasn't been saved.",
                                confirmTitle: "Discard", cancelTitle: "Keep Editing",
                                onConfirm: { router.pop() },
                                onCancel: { showLeaveConfirm = false })
            }
        }
        .sheet(isPresented: $showPicker) {
            ExercisePicker { picked in
                for exercise in picked { vm.add(exercise, unit: settings.weightUnit) }
            }
            .environment(nil as Router?)   // a sheet is not part of the navigation
        }
        .wtBackPill("Routines", action: leave)
        .onAppear { vm.load(routineID: routineID, plans: plans, unit: settings.weightUnit) }
    }

    private func leave() {
        if vm.hasChanges { showLeaveConfirm = true } else { router.pop() }
    }

    /// One exercise with its sets, repetitions and weight.
    private func row(_ item: RoutineExercise) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: WTSpace.s) {
                HStack {
                    Text(workouts.exercise(id: item.exerciseID)?.name ?? "Exercise")
                        .font(.headline).foregroundStyle(WTColor.textPrimary)
                    Spacer(minLength: 8)
                    RowActionButton(title: "Remove") { vm.remove(id: item.id) }
                }
                Stepper("Sets: \(item.sets)", value: Binding(get: { item.sets }, set: { vm.setSets($0, id: item.id) }), in: 1...10)
                Stepper("Reps: \(item.reps)", value: Binding(get: { item.reps }, set: { vm.setReps($0, id: item.id) }), in: 1...50)
                WTTextField(title: "Load (\(settings.weightUnit.label))",
                            text: Binding(get: { vm.loadTexts[item.id] ?? "" }, set: { vm.setLoadText($0, id: item.id) }),
                            prompt: "0", keyboard: .decimalPad, error: vm.loadError(id: item.id))
            }
            .foregroundStyle(WTColor.textPrimary)
        }
    }
}
