import SwiftUI

// Fitness Coach Dashboard — Feature 10
// OWNER: Sayed Hadi
// Design: Figma "Fitness Coach Dashboard_Sayed_202401416".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 62):
//   An overview of assigned members' training. Coaches see workout progress
//   and training feedback only, never meal diaries or private wellness check-
//   ins.
//
// UI elements → what they do:
//   • Header / Back — Returns to Login → Login.
//   • Workspace header — Shows the role, "Assigned members only" and training
//     context.
//   • Today's overview — Shows assigned members and training reviews due.
//   • Search assigned members — Filters only members assigned to this coach.
//   • Member rows — Open the member's permitted training data → Member
//     Progress (coach context).
//   • Review Training button — Reviews workout adherence before sending
//     guidance → Member Progress (coach context).
//   • Log Out button — Ends the role session → Login.

/// The coach's first screen.
struct FitnessCoachDashboardView: View {
    @Environment(SessionStore.self) private var session
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(FeedbackStore.self) private var feedback
    @Environment(WorkoutStore.self) private var workouts      // training data ONLY — no nutrition / wellness stores here
    @Environment(Router.self) private var router
    @State private var vm = StaffDashboardViewModel()

    var body: some View {
        StaffWorkspace(context: .coach, rows: rows, query: $vm.query,
                       onOpen: { id in router.push(.feedback(.memberProgress(memberID: id, context: .coach))) },
                       onLogOut: { session.signOut() })
            .wtBackPillIfPushed("Back", route: .feedback(.coachDashboard))
            .staffOnly(.coach)
    }

    /// The coach's members with a short training summary.
    private var rows: [StaffMemberRow] {
        StaffRoster.members(for: .coach, meName: profile.profile.displayName, social: social).map { member -> StaffMemberRow in
            let training = CoachDataAccess.training(for: member.id, period: .week, workouts: workouts,
                                                    myWeeklyTarget: profile.profile.weeklyTarget)
            return StaffMemberRow(id: member.id, name: member.name, detail: training.weekText,
                                  reviewDue: feedback.isReviewDue(by: .fitnessCoach, for: member.id),
                                  unreadReplies: feedback.unreadReplyCount(for: .fitnessCoach, from: member.id))
        }
    }
}
