import SwiftUI

// Feedback Form — Feature 10
// OWNER: Sayed Hadi
// Design: Figma "Feedback Form", "(advisor)", "(sent)" and "(advisor sent)".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 65):
//   A context-preserving feedback composer. The advisor variant replaces both
//   the category and the content and never widens the coach's access.
//
// UI elements → what they do:
//   • Header / Back — Returns to the member's progress → Member Progress.
//   • To / From header — Shows the recipient member and the sending role.
//   • Context line — Shows the data type and date the feedback is about.
//   • Feedback category — Coach categories only; the advisor context offers
//     nutrition, hydration and sleep categories.
//   • Subject — A clear feedback title.
//   • Guidance — Role-appropriate guidance; no nutrition or medical advice in
//     coach context.
//   • Visible to member note — Explains the recipient and visibility before
//     sending.
//   • Send Feedback button — Saves the role-tagged message and shows a sent
//     confirmation → Feedback Form (sent state).
//   • Cancel button — Discards the unsent message → Member Progress.

struct FeedbackFormView: View {
    let memberID: String
    let context: StaffContext

    @Environment(SessionStore.self) private var session
    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(FeedbackStore.self) private var feedback
    @Environment(NotificationStore.self) private var notifications
    @Environment(Router.self) private var router
    @State private var vm: FeedbackFormViewModel
    @State private var showDiscard = false

    init(memberID: String, context: StaffContext) {
        self.memberID = memberID
        self.context = context
        _vm = State(initialValue: FeedbackFormViewModel(memberID: memberID, context: context))
    }

    private var memberName: String {
        StaffRoster.name(of: memberID, meName: profile.profile.displayName, social: social)
    }

    /// The signed-in staff member's name (from the demo account of their role).
    private var senderName: String {
        session.role.flatMap { DemoAccount.account(for: $0)?.displayName } ?? "Your coach"
    }

    var body: some View {
        Group {
            if !StaffRoster.isAssigned(memberID, to: context) {
                WTScreen(title: "Feedback") {
                    EmptyStateView(systemImage: "person.crop.circle.badge.xmark", title: "Not assigned to you",
                                   message: "You can only send feedback to members on your own roster.")
                }
                .wtBackPill("Member Progress")
            } else if let sent = vm.sent {
                sentState(sent)
                    .wtBackPill(context == .coach ? "Fitness Coach Dashboard" : "Advisor Dashboard") { router.popToRoot() }
            } else {
                form
                    .wtBackPill("Member Progress") { cancel() }
            }
        }
        .staffOnly(context)
    }

    // MARK: Form

    private var form: some View {
        WTScreen(title: "Feedback") {
            VStack(alignment: .leading, spacing: WTSpace.l) {
                if let error = vm.sendError {
                    InlineMessage(text: error, kind: .error)
                }

                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("To").wtSectionLabel()
                                Text(memberName).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            }
                            Spacer(minLength: 8)
                            InfoPill(text: context == .coach ? "From: Fitness Coach" : "From: Advisor", tint: WTColor.violet)
                        }
                        Text(context == .coach ? "About: Training data · \(StaffFormat.weekOf())"
                                               : "About: Nutrition and wellness · \(StaffFormat.weekOf())")
                            .font(.footnote).foregroundStyle(WTColor.textSecondary)
                    }
                }
                .accessibilityElement(children: .combine)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Feedback category").wtSectionLabel()
                    FlowLayout(spacing: 8) {
                        ForEach(vm.categories) { category in
                            SelectableChip(title: category.rawValue, isSelected: vm.category == category) {
                                vm.select(category)
                            }
                        }
                    }
                    if let error = vm.categoryError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                }

                WTTextField(title: "Subject", text: $vm.subject,
                            prompt: context == .coach ? "Great start. Focus on squat depth" : "Nice hydration streak",
                            error: vm.subjectError)

                VStack(alignment: .leading, spacing: 6) {
                    WTTextArea(title: "Guidance", text: $vm.message, prompt: vm.guidancePrompt, lines: 4...10,
                               footnote: vm.messageCounter)
                    if let error = vm.messageError {
                        Text(error).font(.footnote).foregroundStyle(WTColor.error)
                    }
                    Text(context == .coach
                         ? "Training guidance only — no nutrition or medical advice in the coach context."
                         : "General nutrition, hydration and sleep guidance only — not medical advice.")
                        .font(.caption).foregroundStyle(WTColor.textMuted)
                }

                InlineMessage(text: "Visible to \(memberName) in their feedback inbox.", kind: .info)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Send Feedback", systemImage: "paperplane.fill") {
                    _ = vm.send(role: session.role, senderName: senderName, store: feedback, notifications: notifications)
                }
                SecondaryButton(title: "Cancel") { cancel() }
            }
        }
        .overlay {
            if showDiscard {
                WTConfirmDialog(title: "Discard this feedback?",
                                message: "Your message to \(memberName) has not been sent.",
                                confirmTitle: "Discard",
                                cancelTitle: "Keep Writing",
                                onConfirm: {
                                    showDiscard = false
                                    router.pop()
                                },
                                onCancel: { withAnimation(.easeOut(duration: 0.15)) { showDiscard = false } })
            }
        }
    }

    // MARK: Sent state (Figma "Feedback Form (sent)")

    private func sentState(_ message: FeedbackMessage) -> some View {
        WTScreen(title: "Feedback") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                ConfirmationHeader(systemImage: "checkmark",
                                   title: "Feedback sent",
                                   message: "\(memberName) will see your message in their feedback inbox. \(memberID == SocialStore.meID ? "A notification has been sent." : "They are notified on their device.")")
                WTCard {
                    VStack(alignment: .leading, spacing: 4) {
                        StatusPill(text: message.category, tint: WTColor.violet)
                        Text(message.subject).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                        Text(message.body).wtSecondaryText().lineLimit(3)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Back to Dashboard") { router.popToRoot() }
            }
        }
    }

    // MARK: Actions

    /// Cancel / Back keep the member and context: they return to the same Member Progress variant.
    private func cancel() {
        if vm.hasEdits {
            withAnimation(.easeOut(duration: 0.15)) { showDiscard = true }
        } else {
            router.pop()
        }
    }
}
