import SwiftUI

// Member Progress — Feature 10
// OWNER: Sayed Hadi
// Design: Figma "Member Progress" and "Member Progress (advisor)".
// ----------------------------------------------------------------------------
//
// SPEC (design document, page 64):
//   A shared, role-aware layout. The main view is the coach's training
//   context; the advisor alternate is a mutually exclusive variant, not an
//   extra screen or an access toggle.
//
// UI elements → what they do:
//   • Header / Back — Returns to the assigned role dashboard → Fitness Coach
//     Dashboard / Advisor Dashboard.
//   • Member header — Shows the member name and the role context (Coach view:
//     training data only).
//   • Review period filter — Filters permitted records in place.
//   • Weekly workouts — Shows sessions, minutes and total volume.
//   • summary Latest and previous sessions — Show completed training;
//     nutrition and wellness data are not rendered in coach context.
//   • Write Training Feedback — Carries member and training context into the
//     form → Feedback Form.
//   • Header / Back — Returns to the role dashboard.

/// The screen about one member's progress.
struct MemberProgressView: View {
    let memberID: String
    let context: StaffContext

    @Environment(SocialStore.self) private var social
    @Environment(ProfileStore.self) private var profile
    @Environment(FeedbackStore.self) private var feedback
    @Environment(Router.self) private var router
    @State private var period: ReviewPeriod = .week
    @State private var showsAllSent = false

    private var memberName: String {
        StaffRoster.name(of: memberID, meName: profile.profile.displayName, social: social)
    }

    var body: some View {
        Group {
            if StaffRoster.isAssigned(memberID, to: context) {
                content
            } else {
                WTScreen(title: "Member Progress") {
                    EmptyStateView(systemImage: "person.crop.circle.badge.xmark", title: "Not assigned to you",
                                   message: "You can only review members on your own roster.")
                }
            }
        }
        .wtBackPill(context == .coach ? "Fitness Coach Dashboard" : "Advisor Dashboard")
        .staffOnly(context)
    }

    /// The line under a sent message: subject, time and whether it was read.
    private func sentSubtitle(_ message: FeedbackMessage) -> String {
        let new = feedback.replies(to: message.id).filter { $0.isFromMember && !$0.isRead }.count
        let status = new > 0 ? "New reply" : message.isRead ? "Read" : "Not read yet"
        return "\(message.category) · \(message.date.relativeText) · \(status)"
    }

    /// The numbers the role may see, and the feedback already sent.
    private var content: some View {
        let history = feedback.sent(by: context.role, to: memberID)

        return WTScreen(title: memberName) {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                StaffScopePill(context: context)

                FilterChips(options: ReviewPeriod.allCases, selection: $period) { $0.title }

                // Two mutually exclusive variants. Each one reads ONLY its own permitted stores.
                switch context {
                case .coach:
                    CoachTrainingSection(memberID: memberID, period: period)
                case .advisor:
                    AdvisorWellnessSection(memberID: memberID, period: period)
                }

                SectionLabel("Your feedback to \(memberName)")
                if history.isEmpty {
                    Text("No feedback sent yet.").wtSecondaryText()
                } else {
                    ForEach(showsAllSent ? history : Array(history.prefix(3))) { message in
                        NavRow(systemImage: "text.bubble.fill", tint: WTColor.violet, title: message.subject,
                               subtitle: sentSubtitle(message)) {
                            router.push(.feedback(.sentMessage(feedbackID: message.id, context: context)))
                        }
                    }
                    if history.count > 3 {
                        LinkButton(title: showsAllSent ? "Show fewer" : "Show all \(history.count)") {
                            withAnimation(.snappy) { showsAllSent.toggle() }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: context == .coach ? "Write Training Feedback" : "Write Nutrition Feedback",
                              systemImage: "square.and.pencil") {
                    router.push(.feedback(.feedbackForm(memberID: memberID, context: context)))
                }
                SecondaryButton(title: context == .coach ? "Set a Workout Plan" : "Set Nutrition Targets",
                                systemImage: context == .coach ? "list.bullet.clipboard" : "target") {
                    router.push(.feedback(context == .coach ? .coachPlan(memberID: memberID) : .advisorTargets(memberID: memberID)))
                }
            }
        }
    }
}

// MARK: - Coach variant: training only

/// Reads WorkoutStore only. Meals and wellness check-ins are never available here.
private struct CoachTrainingSection: View {
    let memberID: String
    let period: ReviewPeriod

    @Environment(WorkoutStore.self) private var workouts
    @Environment(ProfileStore.self) private var profile
    @Environment(SettingsStore.self) private var settings

    var body: some View {
        let training = CoachDataAccess.training(for: memberID, period: period, workouts: workouts,
                                                myWeeklyTarget: profile.profile.weeklyTarget)

        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Weekly workouts").wtSectionLabel()
                HStack(alignment: .top, spacing: WTSpace.l) {
                    StatBlock(label: "This week", value: "\(training.sessionsThisWeek) / \(training.weeklyTarget)",
                              tint: WTColor.limeText)
                    StatBlock(label: "Sessions", value: "\(training.sessions.count)")
                    StatBlock(label: "Minutes", value: "\(training.minutes)")
                    Spacer(minLength: 0)
                }
                WTProgressBar(value: Double(training.sessionsThisWeek) / Double(max(training.weeklyTarget, 1)))
                Text("Volume in the last \(period.title): \(settings.weightText(training.volumeKg))")
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)

        SectionLabel("Latest sessions")
        if training.sessions.isEmpty {
            EmptyStateView(systemImage: "dumbbell", title: "No sessions in the last \(period.title)")
        } else {
            WTCard(padding: 12) {
                VStack(spacing: 0) {
                    ForEach(Array(training.sessions.prefix(6).enumerated()), id: \.element.id) { index, session in
                        if index > 0 { WTDivider() }
                        HStack(spacing: 12) {
                            IconTile(systemName: "dumbbell.fill", tint: WTColor.orange, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(session.name).font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                                Text("\(session.date.shortDay) · \(session.minutes) min · \(session.sets) sets")
                                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }
}

// MARK: - Advisor variant: nutrition + wellness only

/// Reads NutritionStore and WellnessStore only. Workout sets and loads are never available here.
private struct AdvisorWellnessSection: View {
    let memberID: String
    let period: ReviewPeriod

    @Environment(NutritionStore.self) private var nutrition
    @Environment(WellnessStore.self) private var wellness

    var body: some View {
        let summary = AdvisorDataAccess.nutritionWellness(for: memberID, period: period,
                                                          nutrition: nutrition, wellness: wellness)

        WTCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nutrition and wellness").wtSectionLabel()
                HStack(alignment: .top, spacing: WTSpace.l) {
                    StatBlock(label: "Avg kcal", value: StaffFormat.calories(summary.averageCalories))
                    StatBlock(label: "Water", value: StaffFormat.litres(summary.averageWaterML), unit: "L", tint: WTColor.blue)
                    StatBlock(label: "Sleep", value: StaffFormat.hours(summary.averageSleepHours), unit: "h")
                    Spacer(minLength: 0)
                }
                if let calories = summary.averageCalories {
                    WTProgressBar(value: calories / max(summary.calorieGoal, 1))
                    Text("\(StaffFormat.calories(calories)) of \(StaffFormat.calories(summary.calorieGoal)) kcal goal · \(summary.daysLogged) days logged")
                        .font(.footnote).foregroundStyle(WTColor.textSecondary)
                } else {
                    Text("No meals logged in the last \(period.title).").font(.footnote).foregroundStyle(WTColor.textSecondary)
                }
                Text("Check-in streak: \(summary.checkInStreak) days · Hydration goal met \(summary.hydrationDaysMet) of the last 7 days")
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
            }
        }
        .accessibilityElement(children: .combine)

        SectionLabel("Recent check-ins")
        if summary.recentCheckIns.isEmpty {
            EmptyStateView(systemImage: "checklist", title: "No check-ins in the last \(period.title)")
        } else {
            WTCard(padding: 12) {
                VStack(spacing: 0) {
                    ForEach(Array(summary.recentCheckIns.enumerated()), id: \.element.id) { index, checkIn in
                        if index > 0 { WTDivider() }
                        HStack(spacing: 12) {
                            IconTile(systemName: "heart.text.square.fill", tint: WTColor.blue, size: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(checkIn.date.shortDay).font(.subheadline.weight(.semibold)).foregroundStyle(WTColor.textPrimary)
                                Text(checkInLine(checkIn)).font(.footnote).foregroundStyle(WTColor.textSecondary)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.vertical, 8)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }

        if !summary.goalNames.isEmpty {
            SectionLabel("Wellness goals")
            FlowLayout(spacing: 8) {
                ForEach(summary.goalNames, id: \.self) { name in
                    StatusPill(text: name, tint: WTColor.blue)
                }
            }
        }
    }

    /// "Mood: Good · Water 2,000 ml · Sleep 7.4 h"
    private func checkInLine(_ checkIn: CheckInSummary) -> String {
        var parts: [String] = []
        if let mood = checkIn.mood { parts.append("Mood: \(mood)") }
        parts.append("Water \(Format.number(checkIn.waterML)) ml")
        if checkIn.sleepHours > 0 { parts.append("Sleep \(Format.number(checkIn.sleepHours, decimals: 1)) h") }
        return parts.joined(separator: " · ")
    }
}
