import SwiftUI

// MARK: - FeatureRoute
//
// Every feature owns ONE route enum (in its own folder) that lists its screens and says
// which view each one shows. That keeps merge conflicts away: you only ever edit your
// own feature's route file, never a shared one.
//
//     router.push(.workout(.exerciseDetails(exerciseID: "ex-pushup")))
//
protocol FeatureRoute: Hashable {
    associatedtype Destination: View
    @ViewBuilder var destination: Destination { get }

    /// Example routes (with valid sample IDs) shown in the Developer menu,
    /// so you can jump straight to a screen without building the whole flow first.
    static var samples: [Self] { get }
}

extension FeatureRoute {
    var debugLabel: String { String(describing: self) }
}

// MARK: - Route

/// Every screen you can PUSH onto a navigation stack.
/// (The five tab roots are shown by `MemberTabView`; they have routes too so `popTo` works.)
enum Route: Hashable {
    case auth(AuthRoute)                       // Feature 1   · Ali
    case workout(WorkoutRoute)                 // Feature 2   · Amjad
    case wellness(WellnessRoute)               // Feature 3   · Amjad
    case nutrition(NutritionRoute)             // Feature 4   · Amjad
    case challenges(ChallengeRoute)            // Feature 5   · Hussain
    case community(CommunityRoute)             // Feature 6   · Sayed
    case social(SocialRoute)                   // Feature 7   · Sayed
    case achievements(AchievementRoute)        // Feature 8   · Hussain
    case recommendations(RecommendationRoute)  // Feature 9   · Ali
    case feedback(FeedbackRoute)               // Feature 10  · Sayed
    case admin(AdminRoute)                     // Feature 11  · Hussain
    case shared(SharedRoute)                   // Feature 12  · Ali

    /// Used by the Developer menu.
    static var allSamples: [(feature: String, routes: [Route])] {
        [
            ("01 · Authentication & Onboarding", AuthRoute.samples.map(Route.auth)),
            ("02 · Workout Tracking", WorkoutRoute.samples.map(Route.workout)),
            ("03 · Wellness Goals", WellnessRoute.samples.map(Route.wellness)),
            ("04 · Nutrition Logging", NutritionRoute.samples.map(Route.nutrition)),
            ("05 · Friend Challenges", ChallengeRoute.samples.map(Route.challenges)),
            ("06 · Community Groups", CommunityRoute.samples.map(Route.community)),
            ("07 · Progress Sharing & Friends", SocialRoute.samples.map(Route.social)),
            ("08 · Achievement Badges", AchievementRoute.samples.map(Route.achievements)),
            ("09 · Recommendations & AI", RecommendationRoute.samples.map(Route.recommendations)),
            ("10 · Coach & Advisor Feedback", FeedbackRoute.samples.map(Route.feedback)),
            ("11 · Admin Moderation", AdminRoute.samples.map(Route.admin)),
            ("12 · Profile, Notifications & Settings", SharedRoute.samples.map(Route.shared)),
        ]
    }

    /// The name shown in the developer menu.
    var debugLabel: String {
        switch self {
        case .auth(let r): return r.debugLabel
        case .workout(let r): return r.debugLabel
        case .wellness(let r): return r.debugLabel
        case .nutrition(let r): return r.debugLabel
        case .challenges(let r): return r.debugLabel
        case .community(let r): return r.debugLabel
        case .social(let r): return r.debugLabel
        case .achievements(let r): return r.debugLabel
        case .recommendations(let r): return r.debugLabel
        case .feedback(let r): return r.debugLabel
        case .admin(let r): return r.debugLabel
        case .shared(let r): return r.debugLabel
        }
    }
}

/// Registered once per NavigationStack: `.navigationDestination(for: Route.self) { RouteView(route: $0) }`
struct RouteView: View {
    let route: Route

    var body: some View {
        switch route {
        case .auth(let r): r.destination
        case .workout(let r): r.destination
        case .wellness(let r): r.destination
        case .nutrition(let r): r.destination
        case .challenges(let r): r.destination
        case .community(let r): r.destination
        case .social(let r): r.destination
        case .achievements(let r): r.destination
        case .recommendations(let r): r.destination
        case .feedback(let r): r.destination
        case .admin(let r): r.destination
        case .shared(let r): r.destination
        }
    }
}
