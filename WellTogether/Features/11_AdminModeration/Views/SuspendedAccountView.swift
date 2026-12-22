import SwiftUI

// Suspended Account — what a suspended member sees instead of the app (Sprint 4 · Hussain).
// Shown by RootView while `ModerationStore.activeSuspension(for:)` returns a date.
// It never shows who reported the member or the admin's internal note.
struct SuspendedAccountView: View {
    let until: Date

    @Environment(SessionStore.self) private var session

    var body: some View {
        WTScreen(title: "Account Suspended", subtitle: "You can't use WellTogether until the suspension ends.") {
            WTCard {
                VStack(alignment: .leading, spacing: WTSpace.s) {
                    SectionLabel("Suspended until")
                    Text(until.mediumDate)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(WTColor.textPrimary)
                    Text("An admin decided that activity on this account went against the community guidelines.")
                        .wtSecondaryText()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Text("Your workouts, meals and goals are kept and will be here when you return.")
                .wtSecondaryText()
                .fixedSize(horizontal: false, vertical: true)
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Log Out") { session.signOut() }
            }
        }
    }
}
