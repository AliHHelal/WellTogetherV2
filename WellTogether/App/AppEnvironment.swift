import SwiftUI
import Observation

/// Holds every store in the app. Created once in `WellTogetherApp`.
///
/// Views read what they need with `@Environment`:
///
///     @Environment(WorkoutStore.self) private var workouts
///     @Environment(Router.self) private var router
///
/// Each store has an OWNER (see the header of its file). You can extend your own store freely;
/// please ask the owner before changing someone else's.
@Observable
final class AppEnvironment {

    // Core
    let session: SessionStore
    let router: Router
    let cloudStatus = CloudStatus()

    // Shared between features (Core/Stores)
    let plans: PlanStore
    let activity: ActivityStore
    let blocks: BlockStore

    // Sprint 4 has 8 features, two per member. Folder numbers stay the same.

    // Account, Profile & Analytics (1 + 12) — Ali. `session` above belongs to it too.
    let profile: ProfileStore
    let settings: SettingsStore
    let notifications: NotificationStore
    // Recommendations & AI (9) — Ali
    let recommendations: RecommendationStore

    // Workout Tracking (2) — Amjad
    let workouts: WorkoutStore
    // Nutrition & Wellness Goals (3 + 4) — Amjad
    let nutrition: NutritionStore
    let wellness: WellnessStore
    // Community & Social Feed (6 + 7) — Sayed
    let social: SocialStore
    let community: CommunityStore
    // Coach & Advisor Feedback (10) — Sayed
    let feedback: FeedbackStore
    // Challenges & Badges (5 + 8) — Hussain
    let challenges: ChallengeStore
    let achievements: AchievementStore
    // Admin Moderation (11) — Hussain
    let moderation: ModerationStore

    /// Online, the same session is kept when the stores are replaced for the next person.
    init(session: SessionStore = SessionStore()) {
        self.session = session
        self.router = Router(session: session)

        self.plans = PlanStore()
        self.activity = ActivityStore()
        self.blocks = BlockStore()

        let profile = ProfileStore()
        self.profile = profile
        let settings = SettingsStore()
        self.settings = settings
        let notifications = NotificationStore()
        notifications.settings = settings
        self.notifications = notifications

        self.wellness = WellnessStore()
        self.achievements = AchievementStore()
        self.recommendations = RecommendationStore(profile: profile.profile)

        self.workouts = WorkoutStore()
        self.nutrition = NutritionStore()
        self.social = SocialStore()
        self.feedback = FeedbackStore()
        self.challenges = ChallengeStore()
        self.community = CommunityStore()
        self.moderation = ModerationStore()

        workouts.show(plans.routines.flatMap(\.onlineExercises))
    }

    /// Online: keeps the badges on the public profile up to date (AccountCloudSync).
    @ObservationIgnored var onBadgesChecked: (() -> Void)?

    // MARK: Badges

    /// The numbers badge conditions are checked against. Add a metric here if you add a badge.
    var badgeInputs: BadgeInputs {
        BadgeInputs(values: [
            .workoutsTotal: workouts.sessions.count,
            .workoutsThisWeek: workouts.sessionsThisWeek.count,
            .waterDaysMet: wellness.daysMet(.water),
            .sleepDaysMet: wellness.daysMet(.sleep),
            .checkInStreak: wellness.checkInStreak,
            .groupsJoined: community.joinedGroupIDs.count,
            .groupPosts: community.myPostCount,
            .friendsCount: social.friendIDs.count,
            .mealDaysLogged: nutrition.daysLogged,
            .goalsCreated: wellness.customGoalCount,
            .bestDaySteps: activity.bestDaySteps,
            .challengesFinished: challenges.finishedCount,
            .challengesWon: challenges.wonCount,
        ])
    }

    /// Re-checks badge conditions, remembers the earned date, and posts a notification for new badges.
    /// Call it after saving a workout, a check-in, a post, joining a group, etc.
    func refreshBadges() {
        guard session.isSignedIn else { return }   // online: the data may still be loading
        defer { onBadgesChecked?() }
        let newlyEarned = achievements.refresh(inputs: badgeInputs)
        for badge in newlyEarned {
            notifications.add(AppNotification(
                kind: .badgeEarned,
                title: "Badge earned: \(badge.title)",
                body: badge.summary,
                targetID: badge.id
            ))
        }
    }

    // MARK: Weekly summary

    /// Totals for the last 7 days (today included), for analytics and the AI assistant.
    var weeklySummary: WeeklyLogSummary {
        let today = Date().startOfDay
        let days = (0..<7).map { today.daysAgo($0) }
        let sessions = workouts.sessions(inLast: 7)
        let checkIns = days.compactMap { wellness.checkIns[$0.dayKey] }
        let activityDays = activity.history(days: 7)

        return WeeklyLogSummary(
            workouts: sessions.count,
            weeklyWorkoutTarget: profile.profile.weeklyTarget,
            workoutMinutes: sessions.reduce(0) { $0 + $1.durationMinutes },
            averageCalories: WeeklyLogSummary.average(days.map { nutrition.totals(on: $0).calories }),
            averageWaterML: WeeklyLogSummary.average(checkIns.map(\.waterML)),
            averageSleepHours: WeeklyLogSummary.average(checkIns.map(\.sleepHours)),
            averageSteps: WeeklyLogSummary.average(activityDays.map { Double($0.steps) }),
            activeMinutes: activityDays.reduce(0) { $0 + $1.activeMinutes }
        )
    }
}

extension View {
    /// Puts every store into the SwiftUI environment.
    func injectStores(_ env: AppEnvironment) -> some View {
        self
            .environment(env)
            .environment(env.session)
            .environment(env.router)
            .environment(env.cloudStatus)
            .environment(env.plans)
            .environment(env.activity)
            .environment(env.blocks)
            .environment(env.profile)
            .environment(env.settings)
            .environment(env.notifications)
            .environment(env.wellness)
            .environment(env.achievements)
            .environment(env.recommendations)
            .environment(env.workouts)
            .environment(env.nutrition)
            .environment(env.social)
            .environment(env.feedback)
            .environment(env.challenges)
            .environment(env.community)
            .environment(env.moderation)
    }
}
