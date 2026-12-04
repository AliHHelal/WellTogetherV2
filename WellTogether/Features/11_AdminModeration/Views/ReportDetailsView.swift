import SwiftUI

// Report Details — Feature 11
// OWNER: Hussain
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 70):
//   Evidence review with reasoned action controls. Opening a report never
//   removes content; a separate confirmation dialog is required.
//
// UI elements → what they do:
//   • Header / Back — Returns to the queue → Reported Content.
//   • Report header — Shows ID, status, priority, author, date and reported
//     reason.
//   • Reported content excerpt — Shows the text in context without exposing
//     the reporter.
//   • Decision selector — Chooses an action; destructive choices need
//     confirmation.
//   • Moderation reason — A required rationale stored with the report, admin
//     and timestamp.
//   • Review & Confirm Action button — Opens the confirmation state without
//     applying the decision → Report Details (confirmation dialog).
//   • View Reported User — Inspects the account record → User Management.
//   • button Cancel Review button — Returns to the queue unchanged → Reported
//     Content.
//
// HOW TO BUILD THIS SCREEN:
//   1. Wrap the content in WTScreen(title:) { … } and use the components in Core/Components.
//   2. Read data from your stores with @Environment (see AppEnvironment).
//   3. Navigate with router.push(.feature(.screen)) — routes live in this feature's *Route.swift.
//   4. Keep logic in a ViewModel / repository (see docs/TEAM_GUIDE.md), not in the view.
//   5. Replace the ScreenPlaceholder below with your real UI.

struct ReportDetailsView: View {
    let reportID: String

    var body: some View {
        ScreenPlaceholder(title: "Report Details", feature: "Feature 11", owner: "Hussain",
                          summary: "Evidence review with reasoned action controls. Opening a report never removes content; a separate confirmation dialog is required.")
    }
}
