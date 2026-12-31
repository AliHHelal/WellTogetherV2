import SwiftUI

// Exercise Details — Feature 2
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 26):
//   Readable instructions for the selected exercise. No demonstration photo is
//   needed at wireframe fidelity.
//
// UI elements → what they do:
//   • Header / Back — Returns to the library → Exercise Library.
//   • Exercise title and summary — Shows the exercise name, primary muscles,
//     equipment and level.
//   • How to perform — Numbered step-by-step instructions.
//   • Training reminder — A safety note: use a manageable load and stop if
//     there is pain.
//   • Planned sets — Review the editable set prescription for the session.
//   • Add to Workout button — Adds the exercise and opens the session → Active
//     Workout.
//   • Choose another exercise — Returns to the library without adding →
//     Exercise Library.

/// The screen with an exercise's picture, steps and planned sets.
struct ExerciseDetailsView: View {
    let exerciseID: String
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var vm = ExerciseDetailsViewModel()

    private var exercise: Exercise? { workouts.exercise(id: exerciseID) }

    var body: some View {
        WTScreen(title: exercise?.name ?? "Exercise Details", subtitle: "Exercise instructions & sets") {
            if let exercise {
                if let imageURL = exercise.imageURL {
                    PictureBanner(url: imageURL, showsWholePicture: true, accessibilityLabel: "Picture of \(exercise.name)")
                }
                WTCard {
                    HStack(spacing: WTSpace.m) {
                        IconTile(systemName: exercise.muscleGroup.symbol, tint: WTColor.orange)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(exercise.name)
                                .font(.headline)
                                .foregroundStyle(WTColor.textPrimary)
                            HStack(spacing: WTSpace.s) {
                                StatusPill(text: exercise.muscleGroup.rawValue, tint: WTColor.blue)
                                StatusPill(text: exercise.equipment.title, tint: WTColor.textSecondary)
                                if !exercise.isOnline { StatusPill(text: exercise.level.title, tint: WTColor.orangeText) }
                            }
                        }
                    }
                }

                WTCard {
                    SectionLabel("How to perform")
                    VStack(alignment: .leading, spacing: WTSpace.s) {
                        ForEach(Array(exercise.steps.enumerated()), id: \.offset) { index, step in
                            HStack(alignment: .top, spacing: WTSpace.s) {
                                Text("\(index + 1).")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(WTColor.orangeText)
                                Text(step)
                                    .font(.body)
                                    .foregroundStyle(WTColor.textPrimary)
                            }
                        }
                    }
                }

                if let credit = exercise.credit {
                    Text(credit).font(.footnote).foregroundStyle(WTColor.textSecondary)
                }

                InlineMessage(
                    text: "Use a manageable load, maintain steady breathing, and stop immediately if you feel sharp pain.",
                    kind: .info
                )

                WTCard {
                    HStack {
                        SectionLabel("Planned Sets (\(vm.plannedSets.count))")
                        Spacer()
                        RowActionButton(title: "+ Set") {
                            vm.addSet(defaultLoad: exercise.equipment == .bodyweight ? 0 : 10)
                        }
                    }
                    ForEach(Array(vm.plannedSets.enumerated()), id: \.element.id) { idx, set in
                        PlannedSetRow(number: idx + 1, set: set, unit: settings.weightUnit) { load, reps in
                            vm.updateSet(id: set.id, loadText: load, repsText: reps, unit: settings.weightUnit)
                        }
                    }
                    if vm.plannedSets.count > 1 {
                        LinkButton(title: "Remove last set") { vm.removeLastSet() }
                    }
                }
            } else {
                EmptyStateView(
                    systemImage: "exclamationmark.triangle",
                    title: "Exercise not found",
                    message: "This exercise may have been removed from the catalogue."
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if exercise != nil {
                    PrimaryButton(title: "Add to Workout", systemImage: "plus.circle.fill") {
                        vm.addToWorkout(exerciseID: exerciseID, into: workouts, router: router)
                    }
                }
                LinkButton(title: "Choose another exercise") {
                    router.pop()
                }
            }
        }
        .wtBackPill("Exercise Library")
        .onAppear {
            vm.loadIfNeeded(exercise: exercise)
        }
    }
}

/// One planned set with its weight and repetitions.
private struct PlannedSetRow: View {
    let number: Int
    let set: WorkoutSet
    let unit: WeightUnit
    let onChange: (_ load: String, _ reps: String) -> Void

    @State private var loadText: String = ""
    @State private var repsText: String = ""

    var body: some View {
        HStack(spacing: WTSpace.s) {
            Text("Set \(number)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WTColor.textSecondary)
                .frame(minWidth: 48, alignment: .leading)
            TextField(unit.label, text: $loadText)
                .keyboardType(.decimalPad)
                .textFieldStyle(.roundedBorder)
                .onChange(of: loadText) { _, _ in onChange(loadText, repsText) }
            Text(unit.label).wtSecondaryText()
            TextField("reps", text: $repsText)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
                .onChange(of: repsText) { _, _ in onChange(loadText, repsText) }
            Text("reps").wtSecondaryText()
        }
        .onAppear {
            loadText = FieldText.number(unit.fromKG(set.loadKg), decimals: 1)
            repsText = "\(set.reps)"
        }
    }
}
