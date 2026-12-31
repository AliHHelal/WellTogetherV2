import SwiftUI

// My Profile — Feature 12 · OWNER: Ali Hussain
// Design: Figma "My Profile" (24:3829) and "(saved)" (24:3954) · design document page 74.
//
// The private member profile hub. Public identity is separated from personal tracking and settings.

/// The first screen of the Profile tab.
struct MyProfileView: View {
    @Environment(AppEnvironment.self) private var env
    @Environment(ProfileStore.self) private var profileStore
    @Environment(WorkoutStore.self) private var workouts
    @Environment(SocialStore.self) private var social
    @Environment(AchievementStore.self) private var achievements
    @Environment(Router.self) private var router
    @State private var showSavedBanner = false

    var body: some View {
        let profile = profileStore.profile
        let badgeCount = achievements.earned(inputs: env.badgeInputs).count

        WTScreen(title: "My Profile") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                if showSavedBanner {
                    InlineMessage(text: "Profile saved.", kind: .success)
                        .transition(.opacity)
                }

                HStack(spacing: 14) {
                    AvatarView(name: profile.displayName, symbol: profile.avatarSymbol,
                               imageURL: profile.avatarURL, size: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(profile.displayName)
                            .font(.system(.title3, weight: .bold)).foregroundStyle(WTColor.textPrimary)
                        Text("\(profile.handle) · \(profile.fitnessGoal.title)").wtSecondaryText()
                        Text("\(profile.experience.title) · \(profile.weeklyTarget) sessions a week")
                            .font(.footnote).foregroundStyle(WTColor.textMuted)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)

                WTCard {
                    HStack(alignment: .top) {
                        StatBlock(label: "Workouts", value: "\(workouts.sessions.count)")
                        Spacer(minLength: 0)
                        StatBlock(label: "Friends", value: "\(social.friendIDs.count)")
                        Spacer(minLength: 0)
                        StatBlock(label: "Badges", value: "\(badgeCount)", tint: WTColor.limeText)
                    }
                }

                NavRow(systemImage: "pencil", tint: WTColor.orange, title: "Edit Profile",
                       subtitle: "Name, bio and photo") { router.push(.shared(.editProfile)) }
                NavRow(systemImage: "chart.bar.fill", tint: WTColor.blue, title: "Progress Analytics",
                       subtitle: "Workouts, nutrition, water and sleep") { router.push(.shared(.progressAnalytics)) }
                NavRow(systemImage: "medal.fill", tint: WTColor.lime, title: "Achievements",
                       subtitle: "Badges and milestones") { router.push(.achievements(.dashboard)) }
                NavRow(systemImage: "person.2.fill", tint: WTColor.blue, title: "Friends",
                       subtitle: "Friends, requests and search") { router.push(.social(.friendsList)) }
                NavRow(systemImage: "gearshape.fill", tint: WTColor.orange, title: "Settings",
                       subtitle: "Privacy, notifications and units") { router.push(.shared(.settings)) }
            }
        }
        .task {
            // Edit Profile sets `justSaved`; show the banner once, then clear it.
            guard profileStore.justSaved else { return }
            profileStore.justSaved = false
            withAnimation { showSavedBanner = true }
            try? await Task.sleep(for: .seconds(3))
            withAnimation { showSavedBanner = false }
        }
    }
}
