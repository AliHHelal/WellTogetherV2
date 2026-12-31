import Combine   // Timer.publish
import SwiftUI

// Active Workout — Feature 2
// OWNER: Amjad Hussain
// -----------------------------------------------------------------------------
//
// SPEC (design document, page 27):
//   The session logging screen. Each numbered set has editable load and
//   repetition fields and a completion checkbox. Totals are the sum of
//   completed sets.
//
// UI elements → what they do:
//   • Header / Back — Returns to the Workout Dashboard; no data is submitted →
//     Workout Dashboard.
//   • Session header — Shows the workout name, date, number of exercises and
//     elapsed time.
//   • Exercise set rows — Edit kg and repetitions for each set and tick
//     completion.
//   • Add Set button — Adds a numbered set to the exercise; totals update only
//     for completed sets.
//   • Rest timer — Timer controls run in place with no change of screen.
//   • Finish Workout button — Reviews duration, sets and volume before saving
//     → Workout Summary.

/// The screen shown during a workout.
struct ActiveWorkoutView: View {
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router
    @State private var vm = ActiveWorkoutViewModel()
    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        WTScreen(title: vm.sessionName, subtitle: "\(Date().mediumDate) · \(vm.exercises.count) exercises") {
            WTCard(tint: WTColor.orange.opacity(0.06)) {
                HStack {
                    StatBlock(label: "Elapsed", value: vm.elapsedText, tint: WTColor.orangeText)
                    Spacer()
                    StatBlock(label: "Completed Sets", value: "\(vm.completedSetsCount)", tint: WTColor.limeText)
                    Spacer()
                    StatBlock(label: "Volume", value: settings.weightText(vm.totalVolumeKg))
                }
            }

            WTCard {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        SectionLabel("Rest Timer")
                        Text(vm.restTimerActive ? vm.restText : "Ready (60s)")
                            .font(.headline)
                            .foregroundStyle(vm.restTimerActive ? WTColor.blue : WTColor.textPrimary)
                    }
                    Spacer()
                    if vm.restTimerActive {
                        RowActionButton(title: "Stop") { vm.stopRest() }
                    } else {
                        RowActionButton(title: "Start 60s", style: .filled) { vm.startRest(seconds: 60) }
                    }
                }
            }

            if let err = vm.validationError {
                InlineMessage(text: err, kind: .error)
            }

            ForEach(vm.exercises) { logged in
                let exercise = workouts.exercise(id: logged.exerciseID)
                WTCard {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(exercise?.name ?? "Exercise")
                                .font(.headline)
                                .foregroundStyle(WTColor.textPrimary)
                            Text(exercise?.muscleGroup.rawValue ?? "")
                                .wtSecondaryText()
                        }
                        Spacer()
                        RowActionButton(title: "+ Add Set") {
                            let defaultLoad: Double = exercise?.equipment == .bodyweight ? 0 : 10
                            vm.addSet(for: logged.exerciseID, defaultLoad: defaultLoad)
                        }
                    }

                    ForEach(Array(logged.sets.enumerated()), id: \.element.id) { index, set in
                        ActiveSetRow(
                            number: index + 1,
                            set: set,
                            unit: settings.weightUnit,
                            onLoadChange: { vm.updateLoad(exerciseID: logged.exerciseID, setID: set.id, text: $0, unit: settings.weightUnit) },
                            onRepsChange: { vm.updateReps(exerciseID: logged.exerciseID, setID: set.id, text: $0) },
                            onToggle: { vm.toggleCompleted(exerciseID: logged.exerciseID, setID: set.id) }
                        )
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Finish Workout", systemImage: "checkmark.circle.fill") {
                    vm.finishWorkout(into: workouts, router: router)
                }
                LinkButton(title: "Discard Workout") {
                    vm.showDiscardConfirm = true
                }
            }
        }
        .overlay {
            if vm.showDiscardConfirm {
                WTConfirmDialog(
                    title: "Discard workout?",
                    message: "Your current sets will not be saved to history.",
                    confirmTitle: "Discard",
                    onConfirm: {
                        vm.showDiscardConfirm = false
                        vm.discardAndExit(store: workouts, router: router)
                    },
                    onCancel: { vm.showDiscardConfirm = false }
                )
            }
        }
        .wtBackPill("Workout")
        .onAppear { vm.load(from: workouts) }
        .onDisappear { vm.keepProgress(in: workouts) }
        .onReceive(ticker) { _ in vm.tick() }
    }
}

/// One set: weight, repetitions and a button to mark it done.
struct ActiveSetRow: View {
    let number: Int
    let set: WorkoutSet
    let unit: WeightUnit
    let onLoadChange: (String) -> Void
    let onRepsChange: (String) -> Void
    let onToggle: () -> Void

    @State private var loadText: String = ""
    @State private var repsText: String = ""

    var body: some View {
        HStack(spacing: WTSpace.s) {
            Text("#\(number)")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(WTColor.textSecondary)
                .frame(minWidth: 28, alignment: .leading)

            TextField(unit.label, text: $loadText)
                .keyboardType(.decimalPad)
                .textFieldStyle(.roundedBorder)
                .onChange(of: loadText) { _, newValue in onLoadChange(newValue) }
            Text(unit.label)
                .wtSecondaryText()

            TextField("reps", text: $repsText)
                .keyboardType(.numberPad)
                .textFieldStyle(.roundedBorder)
                .onChange(of: repsText) { _, newValue in onRepsChange(newValue) }
            Text("reps")
                .wtSecondaryText()

            Button(action: onToggle) {
                Image(systemName: set.completed ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(set.completed ? WTColor.limeText : WTColor.textMuted)
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(set.completed ? "Mark set \(number) incomplete" : "Mark set \(number) complete")
        }
        .onAppear {
            loadText = FieldText.number(unit.fromKG(set.loadKg), decimals: 1)
            repsText = "\(set.reps)"
        }
    }
}
