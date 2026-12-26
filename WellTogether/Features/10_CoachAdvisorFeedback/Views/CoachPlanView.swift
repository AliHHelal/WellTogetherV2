import SwiftUI

// Set a Workout Plan — Coach & Advisor Feedback (Sprint 4)
// OWNER: Sayed Hadi
// The coach builds a routine from the exercise library. It appears in the member's Routines, marked "From your coach".

struct CoachPlanView: View {
    let memberID: String

    @Environment(SessionStore.self) private var session
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(PlanStore.self) private var plans
    @Environment(FeedbackStore.self) private var feedback
    @Environment(WorkoutStore.self) private var workouts      // exercise library only
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @State private var vm = CoachPlanViewModel()
    @State private var showDiscard = false

    private var memberName: String { StaffRoster.name(of: memberID, meName: profile.profile.displayName, social: social) }

    var body: some View {
        WTScreen(title: "Workout Plan", subtitle: "For \(memberName)") {
            if !StaffRoster.isAssigned(memberID, to: .coach) {
                EmptyStateView(systemImage: "person.crop.circle.badge.xmark", title: "Not assigned to you",
                               message: "You can only plan for members on your own roster.")
            } else if !StaffRoster.canPlan(for: memberID) {
                EmptyStateView(systemImage: "icloud.slash", title: "Not available for demo members",
                               message: "This member's data isn't on this device. Plans reach other members when the app is online.")
            } else if let saved = vm.savedName {
                InlineMessage(text: "\(saved) was sent. \(memberName) can find it in Workout → Routines.", kind: .success)
            } else {
                form
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if vm.savedName == nil && StaffRoster.canPlan(for: memberID) {
                    PrimaryButton(title: "Send Plan", systemImage: "paperplane.fill") {
                        _ = vm.send(to: memberID, role: session.role, coachName: session.nameForMembers, plans: plans,
                                    feedback: feedback, notifications: notifications)
                    }
                    LinkButton(title: "Cancel", action: leave)
                } else {
                    PrimaryButton(title: "Done") { router.pop() }
                }
            }
        }
        .overlay {
            if showDiscard {
                WTConfirmDialog(title: "Discard this plan?", message: "It hasn't been sent.",
                                confirmTitle: "Discard", cancelTitle: "Keep Editing",
                                onConfirm: { router.pop() }, onCancel: { showDiscard = false })
            }
        }
        .wtBackPill("Member Progress", action: leave)
        .staffOnly(.coach)
    }

    private func leave() {
        if vm.savedName == nil && vm.hasEdits { showDiscard = true } else { router.pop() }
    }

    @ViewBuilder
    private var form: some View {
        WTTextField(title: "Plan name", text: $vm.name, prompt: "Full body, week 1", error: vm.nameError)

        VStack(alignment: .leading, spacing: WTSpace.s) {
            SectionLabel("Exercises")
            if let error = vm.listError { InlineMessage(text: error, kind: .error) }
            ForEach(vm.items) { item in
                WTCard {
                    VStack(alignment: .leading, spacing: WTSpace.s) {
                        HStack {
                            Text(workouts.exercise(id: item.exerciseID)?.name ?? "Exercise")
                                .font(.headline)
                            Spacer(minLength: 8)
                            RowActionButton(title: "Remove") { vm.remove(item.id) }
                                .fixedSize()
                        }
                        Stepper("Sets: \(item.sets)",
                                value: Binding(get: { item.sets }, set: { new in vm.change(item.id) { $0.sets = new } }), in: 1...10)
                        Stepper("Reps: \(item.reps)",
                                value: Binding(get: { item.reps }, set: { new in vm.change(item.id) { $0.reps = new } }), in: 1...50)
                        Stepper("Load: \(Format.number(item.loadKg, decimals: 1)) kg",
                                value: Binding(get: { item.loadKg }, set: { new in vm.change(item.id) { $0.loadKg = new } }),
                                in: 0...300, step: 2.5)
                    }
                    .foregroundStyle(WTColor.textPrimary)
                }
            }
            Menu {
                ForEach(MuscleGroup.allCases) { group in
                    Menu(group.rawValue) {
                        ForEach(workouts.exercises.filter { $0.muscleGroup == group }) { exercise in
                            Button(exercise.name) { vm.add(exercise) }
                        }
                    }
                }
            } label: {
                Label("Add Exercise", systemImage: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(WTColor.textPrimary)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .wtGlass(radius: WTRadius.control)
            }
        }

        WTTextArea(title: "Note for the member (optional)", text: $vm.note, prompt: "Rest 60 seconds between sets", lines: 2...4)
        WTCard(padding: 14) {
            VStack(alignment: .leading, spacing: WTSpace.s) {
                ToggleRow(title: "Plan the first session", subtitle: "Adds it to the member's schedule", isOn: $vm.plansFirstDay)
                if vm.plansFirstDay {
                    DatePicker("Day", selection: $vm.firstDay, in: Date().startOfDay..., displayedComponents: .date)
                        .tint(WTColor.orange)
                }
            }
        }
    }
}
