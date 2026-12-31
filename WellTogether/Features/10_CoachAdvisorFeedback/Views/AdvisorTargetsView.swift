import SwiftUI

// Set Nutrition Targets — Coach & Advisor Feedback (Sprint 4)
// OWNER: Sayed Hadi
// Replaces the member's daily targets. The member sees that their advisor set them and can change them.

/// The screen where an advisor sets nutrition targets.
struct AdvisorTargetsView: View {
    let memberID: String

    @Environment(SessionStore.self) private var session
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(NutritionStore.self) private var nutrition
    @Environment(FeedbackStore.self) private var feedback
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @State private var vm = AdvisorTargetsViewModel()

    private var memberName: String { StaffRoster.name(of: memberID, meName: profile.profile.displayName, social: social) }
    private var isAssigned: Bool { StaffRoster.isAssigned(memberID, to: .advisor) }

    var body: some View {
        WTScreen(title: "Nutrition Targets", subtitle: "Per day, for \(memberName)") {
            if !isAssigned {
                EmptyStateView(systemImage: "person.crop.circle.badge.xmark", title: "Not assigned to you",
                               message: "You can only set targets for members on your own roster.")
            } else if !StaffRoster.canPlan(for: memberID) {
                EmptyStateView(systemImage: "icloud.slash", title: "Not available for demo members",
                               message: "This member's data isn't on this device. Targets reach other members when the app is online.")
            } else if vm.isSaved {
                InlineMessage(text: "Targets saved. \(memberName) has been told.", kind: .success)
            } else {
                if let error = vm.error { InlineMessage(text: error, kind: .error) }
                WTTextField(title: "Calories (kcal)", text: $vm.calories, prompt: "2000", keyboard: .decimalPad)
                WTTextField(title: "Protein (g)", text: $vm.protein, prompt: "120", keyboard: .decimalPad)
                WTTextField(title: "Carbs (g)", text: $vm.carbs, prompt: "220", keyboard: .decimalPad)
                WTTextField(title: "Fat (g)", text: $vm.fat, prompt: "65", keyboard: .decimalPad)
                Text("General guidance, not a medical prescription. The member can change these.")
                    .font(.footnote).foregroundStyle(WTColor.textMuted)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                if isAssigned && StaffRoster.canPlan(for: memberID) && !vm.isSaved {
                    PrimaryButton(title: "Save Targets") {
                        _ = vm.save(for: memberID, role: session.role, advisorName: session.nameForMembers,
                                    nutrition: nutrition, feedback: feedback, notifications: notifications)
                    }
                    LinkButton(title: "Cancel") { router.pop() }
                } else {
                    PrimaryButton(title: "Done") { router.pop() }
                }
            }
        }
        .wtBackPill("Member Progress")
        .onAppear { vm.load(AdvisorDataAccess.targets(for: memberID, nutrition: nutrition)) }
        .staffOnly(.advisor)
    }
}
