import SwiftUI

// Reported Content — Feature 11 · OWNER: Hussain
// Design: Figma "Reported Content" (24:3281) · design document page 69.
//
// SPEC (design document, page 69):
//   Pending reports with reason, priority and content type. Selecting a report
//   opens the evidence before any action.
//
// UI elements → what they do:
//   • Header / Back — Returns to the dashboard → Admin Dashboard.
//   • Queue filter — Filters reports by status in place (plus a priority filter).
//   • Search reports — Filters moderation records.
//   • Report rows — Show report ID, priority, content type and reason; opening
//     one → Report Details.
//   • Back to Admin Dashboard button — Returns without changing report status → Admin
//     Dashboard.
//
// MVVM: ReportedContentViewModel builds the filtered list; this screen never changes a report.

struct ReportedContentView: View {
    @Environment(ModerationStore.self) private var store
    @Environment(Router.self) private var router
    @State private var viewModel = ReportedContentViewModel()

    var body: some View {
        @Bindable var vm = viewModel
        let results = vm.filtered(store)

        WTScreen(title: "Reported Content", subtitle: "Open a report to review the evidence before any action.") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                FilterChips(options: ReportedContentViewModel.StatusFilter.allCases, selection: $vm.status) { $0.rawValue }
                FilterChips(options: ReportedContentViewModel.PriorityFilter.allCases, selection: $vm.priority) {
                    $0 == .all ? "Any priority" : "\($0.rawValue) priority"
                }
                WTSearchField(text: $vm.search, prompt: "Search reports")

                if results.isEmpty {
                    EmptyStateView(systemImage: "tray",
                                   title: store.reports.isEmpty ? "No reports yet" : "No reports match",
                                   message: store.reports.isEmpty ? "Reports from members appear here." : "Try another filter or search.")
                } else {
                    Text("\(results.count) report\(results.count == 1 ? "" : "s")")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    ForEach(results) { report in
                        ReportRowCard(report: report)
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                SecondaryButton(title: "Back to Admin Dashboard") { router.popToRoot() }
            }
        }
        .wtBackPill("Admin Dashboard")
        .adminOnly()
    }
}
