import SwiftUI

// Advisor Dashboard — Feature 10
// OWNER: Sayed Hadi
// Design: Figma "Advisor Dashboard_Sayed_202401416".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 63):
//   A separate dashboard for assigned members' nutrition and wellness.
//   Advisors never see workout sets or training loads.
//
// UI elements → what they do:
//   • Header / Back — Returns to Login → Login.
//   • Workspace header — Shows the role, "Assigned members only" and nutrition
//     and wellness context.
//   • Today's overview — Shows assigned members and check-ins to review.
//   • Search assigned members — Filters only members assigned to this advisor.
//   • Member rows — Open permitted nutrition and wellness data → Member
//     Progress (advisor context).
//   • Review Wellness button — Reviews nutrition totals, hydration and sleep
//     before feedback → Member Progress (advisor context).
//   • Log Out button — Ends the advisor session → Login.

/// The advisor's first screen.
struct AdvisorDashboardView: View {
    @Environment(SessionStore.self) private var session
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(FeedbackStore.self) private var feedback
    @Environment(NutritionStore.self) private var nutrition   // nutrition + wellness ONLY — no WorkoutStore here
    @Environment(WellnessStore.self) private var wellness
    @Environment(Router.self) private var router
    @State private var vm = StaffDashboardViewModel()

    var body: some View {
        StaffWorkspace(context: .advisor, rows: rows, query: $vm.query,
                       onOpen: { id in router.push(.feedback(.memberProgress(memberID: id, context: .advisor))) },
                       onLogOut: { session.signOut() })
            .wtBackPillIfPushed("Back", route: .feedback(.advisorDashboard))
            .staffOnly(.advisor)
    }

    /// The advisor's members with a short wellness summary.
    private var rows: [StaffMemberRow] {
        StaffRoster.members(for: .advisor, meName: profile.profile.displayName, social: social).map { member -> StaffMemberRow in
            let summary = AdvisorDataAccess.nutritionWellness(for: member.id, period: .week,
                                                              nutrition: nutrition, wellness: wellness)
            return StaffMemberRow(id: member.id, name: member.name, detail: summary.rowText,
                                  reviewDue: feedback.isReviewDue(by: .advisor, for: member.id),
                                  unreadReplies: feedback.unreadReplyCount(for: .advisor, from: member.id))
        }
    }
}
