import SwiftUI

/// Feature 1 · Ali Hussain — the screens in this feature.
/// Add a case here when you add a screen, then show it in `destination`.
enum AuthRoute: FeatureRoute {
    case welcome
    case login
    case signUp
    case forgotPassword
    case fitnessGoalOnboarding
    case experienceLevelSelection

    /// Opens the right screen for each route.
    @ViewBuilder var destination: some View {
        switch self {
        case .welcome: WelcomeView()
        case .login: LoginView()
        case .signUp: SignUpView()
        case .forgotPassword: ForgotPasswordView()
        case .fitnessGoalOnboarding: FitnessGoalOnboardingView()
        case .experienceLevelSelection: ExperienceLevelSelectionView()
        }
    }

    /// Example routes for the developer menu.
    static var samples: [AuthRoute] {
        [
            .welcome,
            .login,
            .signUp,
            .forgotPassword,
            .fitnessGoalOnboarding,
            .experienceLevelSelection,
        ]
    }
}
