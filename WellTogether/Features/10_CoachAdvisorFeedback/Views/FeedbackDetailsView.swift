import SwiftUI

// Feedback Details — Feature 10
// OWNER: Sayed Hadi
// Design: Figma "Feedback Details" and "Feedback Details (advisor)".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 67):
//   The full feedback text with sender role, timestamp and a relevant next
//   step.
//
// UI elements → what they do:
//   • Header / Back — Returns to the inbox → Member Feedback Inbox.
//   • Sender header — Shows the sender, role, category and time.
//   • Read status — Shows that the message has been read.
//   • Message text — The full guidance.
//   • Related progress — Shows the member's current weekly workouts and latest
//     session.
//   • Review My Workouts button — Opens the member's workout tab, not the
//     coach dashboard → Workout Dashboard.
//   • Back to Feedback Inbox — Returns to messages → Member Feedback Inbox.
//   • Feature: Admin Moderation —

/// The screen where a member reads one message.
struct FeedbackDetailsView: View {
    let feedbackID: String

    @Environment(SessionStore.self) private var session
    @Environment(FeedbackStore.self) private var feedback
    @Environment(NotificationStore.self) private var notifications
    @Environment(WorkoutStore.self) private var workouts
    @Environment(NutritionStore.self) private var nutrition
    @Environment(WellnessStore.self) private var wellness
    @Environment(ProfileStore.self) private var profile
    @Environment(SettingsStore.self) private var settings
    @Environment(Router.self) private var router

    var body: some View {
        Group {
            // A member only ever opens messages addressed to them.
            if let message = feedback.message(id: feedbackID), message.memberID == SocialStore.meID {
                content(message)
            } else {
                WTScreen(title: "Feedback") {
                    EmptyStateView(systemImage: "tray", title: "Message not found",
                                   message: "It may have been removed.")
                    SecondaryButton(title: "Back to Feedback Inbox") { router.popTo(.feedback(.inbox)) }
                }
            }
        }
        .wtBackPill("Feedback Inbox")
        .memberOnly()
        .onAppear(perform: markRead)
    }

    /// The message, the member's progress and the replies.
    private func content(_ message: FeedbackMessage) -> some View {
        WTScreen(title: "Feedback") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                WTCard {
                    HStack(spacing: 12) {
                        PersonAvatar(member: Member(id: "staff-\(message.senderRole.rawValue)",
                                                    displayName: message.senderName, bio: ""), size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(message.senderName).font(.body.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                            Text("\(message.senderRole.title) · \(message.area) · \(message.date.relativeText)")
                                .font(.footnote).foregroundStyle(WTColor.textSecondary)
                        }
                        Spacer(minLength: 0)
                        StatusPill(text: message.isRead ? "Read" : "Unread", tint: WTColor.violet)
                    }
                }
                .accessibilityElement(children: .combine)

                WTCard {
                    VStack(alignment: .leading, spacing: 10) {
                        StatusPill(text: message.category, tint: WTColor.violet)
                        Text(message.subject).wtHeading().fixedSize(horizontal: false, vertical: true)
                        Text(message.body)
                            .font(.body)
                            .foregroundStyle(WTColor.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                        Text("Sent \(message.date.mediumDate)").font(.caption).foregroundStyle(WTColor.textMuted)
                        if message.senderRole == .advisor {
                            Text("This is general guidance, not medical advice.")
                                .font(.caption).foregroundStyle(WTColor.textMuted)
                        }
                    }
                }

                FeedbackThread(messageID: message.id, viewerIsMember: true) { text in
                    try feedback.replyAsMember(text, to: message.id, name: profile.profile.displayName)
                }

                relatedProgress(message)
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                nextStepButton(message)
                SecondaryButton(title: "Back to Feedback Inbox") { router.popTo(.feedback(.inbox)) }
            }
        }
    }

    // MARK: Related progress (the member's OWN data)

    /// The member's own numbers that fit the subject of the message.
    @ViewBuilder
    private func relatedProgress(_ message: FeedbackMessage) -> some View {
        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Related progress").wtSectionLabel()
                HStack(alignment: .top, spacing: WTSpace.l) {
                    switch FeedbackCategory(rawValue: message.category) {
                    case .nutrition?:
                        StatBlock(label: "Today", value: Format.number(nutrition.todayCalories), unit: "kcal")
                        StatBlock(label: "Goal", value: Format.number(nutrition.targets.calories), unit: "kcal")
                    case .hydration?:
                        StatBlock(label: "Water today", value: settings.volumeText(wellness.todayWaterML), tint: WTColor.blue)
                        StatBlock(label: "Target", value: settings.volumeText(wellness.waterGoal?.dailyTarget ?? 2000))
                    case .sleep?:
                        StatBlock(label: "Last night", value: Format.number(wellness.todaySleepHours, decimals: 1), unit: "h")
                        StatBlock(label: "Check-in streak", value: "\(wellness.checkInStreak)", unit: "days", tint: WTColor.limeText)
                    default:
                        StatBlock(label: "This week",
                                  value: "\(workouts.sessionsThisWeek.count) / \(profile.profile.weeklyTarget)",
                                  tint: WTColor.limeText)
                        StatBlock(label: "Latest", value: workouts.latestSession?.date.compactDay ?? "–")
                    }
                    Spacer(minLength: 0)
                }
            }
        }
    }

    /// Opens the part of the app that the message is about.
    @ViewBuilder
    private func nextStepButton(_ message: FeedbackMessage) -> some View {
        switch FeedbackCategory(rawValue: message.category) {
        case .nutrition?:
            PrimaryButton(title: "Review My Nutrition", systemImage: "fork.knife") { router.openTab(.nutrition) }
        case .hydration?, .sleep?:
            PrimaryButton(title: "Review My Goals", systemImage: "scope") { router.push(.wellness(.goalsDashboard)) }
        default:
            PrimaryButton(title: "Review My Workouts", systemImage: "dumbbell.fill") { router.openTab(.workout) }
        }
    }

    // MARK: Read status

    /// Opening the message marks it read, and clears its notification too.
    private func markRead() {
        guard session.role == .member,
              let message = feedback.message(id: feedbackID), message.memberID == SocialStore.meID else { return }
        feedback.markRead(message.id)
        feedback.markRepliesRead(in: message.id, openedByMember: true)
        for item in notifications.items where item.targetID == message.id && !item.isRead {
            notifications.markRead(item.id)
        }
    }
}
