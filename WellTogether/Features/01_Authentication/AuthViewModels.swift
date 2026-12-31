import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ View models for Authentication & Onboarding.  OWNER: Ali Hussain (F1)   │
// │ Views only lay out; validation and "what happens on submit" live here.   │
// └──────────────────────────────────────────────────────────────────────────┘

// MARK: - Login

/// The login form: checks the fields and signs the user in.
@MainActor
@Observable
final class LoginViewModel {
    var email = ""
    var password = ""
    private(set) var showFieldErrors = false
    /// The single neutral error for wrong credentials (never says which field).
    private(set) var credentialsError: String? = nil
    private(set) var isSubmitting = false

    static let incorrectCredentials = "Incorrect email or password. Please try again."

    /// What Login decided to do after a successful check.
    enum Outcome: Equatable {
        case signedIn(UserRole)
        case needsOnboarding
    }

    /// The message under the email field. Nothing is shown until the first try.
    var emailError: String? {
        guard showFieldErrors else { return nil }
        if email.trimmingCharacters(in: .whitespaces).isEmpty { return "Enter your email address." }
        return AuthValidation.isValidEmail(email) ? nil : "Enter a valid email address."
    }

    /// The message under the password field.
    var passwordError: String? {
        guard showFieldErrors else { return nil }
        return password.isEmpty ? "Enter your password." : nil
    }

    func fieldsChanged() {
        credentialsError = nil
    }

    /// Validates, then checks the credentials. Returns nil when the screen should stay (errors are shown).
    func submit(session: SessionStore, profile: ProfileStore) async -> Outcome? {
        showFieldErrors = true
        credentialsError = nil
        guard emailError == nil, passwordError == nil else { return nil }

        if Persistence.isOnline {
            isSubmitting = true
            defer { isSubmitting = false }
            do {
                return try await session.logInOnline(email: email, password: password)
            } catch {
                password = ""
                credentialsError = error.localizedDescription
                return nil
            }
        }

        isSubmitting = true
        try? await Task.sleep(for: .milliseconds(350))   // brief "Signing in…" state, like a real request
        isSubmitting = false

        guard let role = session.authenticate(email: email, password: password) else {
            password = ""
            credentialsError = Self.incorrectCredentials
            return nil
        }

        if role == .member, let member = session.registeredMember(email: email) {
            if !member.onboardingComplete {
                session.beginOnboarding(displayName: member.displayName, email: member.email)
                return .needsOnboarding
            }
            restoreProfileIdentity(name: member.displayName, email: member.email, profile: profile)
        } else if role == .member, let demo = DemoAccount.find(email: email) {
            restoreProfileIdentity(name: demo.displayName, email: demo.email, profile: profile)
        }
        session.signIn(as: role, email: email)
        return .signedIn(role)
    }

    /// Demo data has one member profile; switching member accounts puts that account's name and email on it.
    private func restoreProfileIdentity(name: String, email: String, profile: ProfileStore) {
        guard profile.profile.email.lowercased() != email.lowercased() else { return }
        var updated = profile.profile
        updated.displayName = name
        updated.email = email
        updated.username = ""
        profile.save(updated)
    }
}

// MARK: - Sign Up

/// The sign-up form: checks every field and creates the account.
@MainActor
@Observable
final class SignUpViewModel {
    var displayName = ""
    var email = ""
    var password = ""
    var confirmPassword = ""
    var acceptedTerms = false
    private(set) var showErrors = false
    private(set) var emailTaken = false
    private(set) var isSubmitting = false
    /// A problem that isn't about one field (offline, too many attempts).
    private(set) var submitError: String? = nil

    static let mismatchMessage = "Passwords do not match. Please re-enter them."

    /// The message under the name field.
    var nameError: String? {
        guard showErrors else { return nil }
        return displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Enter a display name." : nil
    }

    /// The message under the email field. It also reports an email that is already used.
    var emailError: String? {
        guard showErrors else { return nil }
        if emailTaken { return "An account with this email already exists. Try logging in." }
        if email.trimmingCharacters(in: .whitespaces).isEmpty { return "Enter your email address." }
        return AuthValidation.isValidEmail(email) ? nil : "Enter a valid email address."
    }

    /// The message under the password field.
    var passwordError: String? {
        guard showErrors else { return nil }
        return AuthValidation.passwordProblem(password, email: email)
    }

    var passwordsMatch: Bool { password == confirmPassword }

    /// The message under the second password field.
    var confirmError: String? {
        guard showErrors else { return nil }
        if confirmPassword.isEmpty { return "Re-enter your password." }
        return passwordsMatch ? nil : "Passwords do not match"
    }

    /// The banner at the top (Figma alternate frame "passwords do not match").
    var bannerError: String? {
        guard showErrors else { return nil }
        if !confirmPassword.isEmpty && !passwordsMatch { return Self.mismatchMessage }
        return submitError
    }

    /// The message shown when the terms are not accepted.
    var consentError: String? {
        guard showErrors else { return nil }
        return acceptedTerms ? nil : "Accept the terms and privacy notice to continue."
    }

    func emailChanged() { emailTaken = false }

    func toggleConsent() { acceptedTerms.toggle() }

    /// Creates a MEMBER account and starts onboarding. Returns true when onboarding should open.
    func submit(session: SessionStore) async -> Bool {
        showErrors = true
        emailTaken = false
        submitError = nil
        guard nameError == nil, emailError == nil, passwordError == nil, confirmError == nil, consentError == nil else {
            return false
        }
        isSubmitting = true
        defer { isSubmitting = false }
        if Persistence.isOnline {
            do {
                try await session.signUpOnline(displayName: displayName, email: email, password: password)
                return true
            } catch AuthFailure.emailTaken {
                emailTaken = true
            } catch {
                submitError = error.localizedDescription
            }
            return false
        }
        switch session.registerDemoMember(displayName: displayName, email: email, password: password) {
        case .created:
            return true
        case .emailTaken:
            emailTaken = true
            return false
        case .invalidInput:
            return false
        }
    }
}

// MARK: - Forgot Password

/// The forgot password form.
@MainActor
@Observable
final class ForgotPasswordViewModel {
    var email = ""
    private(set) var showErrors = false
    /// Set once the request is "sent". The same message is shown whether or not the address exists.
    private(set) var sentTo: String? = nil
    private(set) var submitError: String? = nil
    private(set) var isSubmitting = false

    /// The message under the email field.
    var emailError: String? {
        guard showErrors else { return nil }
        if email.trimmingCharacters(in: .whitespaces).isEmpty { return "Enter your email address." }
        return AuthValidation.isValidEmail(email) ? nil : "Enter a valid email address."
    }

    /// Never says whether the address has an account.
    func submit(session: SessionStore) async {
        showErrors = true
        submitError = nil
        guard emailError == nil else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        if let online = session.online {
            do { try await online.auth.sendPasswordReset(email: SessionStore.normalise(email)) }
            catch {
                submitError = error.localizedDescription
                return
            }
        } else {
            try? await Task.sleep(for: .milliseconds(350))
        }
        sentTo = SessionStore.normalise(email)
    }

    /// Clears the result, so another email can be tried.
    func reset() {
        sentTo = nil
        showErrors = false
    }
}

// MARK: - Onboarding step 1

/// The first onboarding step: goal, weekly target and wellness priorities.
@MainActor
@Observable
final class FitnessGoalOnboardingViewModel {
    private(set) var draft: OnboardingDraft
    private(set) var showErrors = false

    static let minTarget = 1
    static let maxTarget = 7

    init(draft: OnboardingDraft) {
        self.draft = draft
    }

    /// The message shown when no goal is chosen.
    var goalError: String? {
        guard showErrors else { return nil }
        return draft.goal == nil ? "Choose a primary goal." : nil
    }

    /// Saves the chosen goal in the draft.
    func selectGoal(_ goal: FitnessGoal, session: SessionStore) {
        draft.goal = goal
        session.saveOnboardingDraft(draft)
    }

    /// Keeps the target between the smallest and largest allowed, then saves the draft.
    func setWeeklyTarget(_ value: Int, session: SessionStore) {
        draft.weeklyTarget = min(Self.maxTarget, max(Self.minTarget, value))
        session.saveOnboardingDraft(draft)
    }

    /// Adds the priority, or removes it if it was already chosen.
    func togglePriority(_ priority: WellnessPriority, session: SessionStore) {
        if draft.priorities.contains(priority) {
            draft.priorities.remove(priority)
        } else {
            draft.priorities.insert(priority)
        }
        session.saveOnboardingDraft(draft)
    }

    /// Keeps the choices on the session and says whether step 2 may open.
    func continueTapped(session: SessionStore) -> Bool {
        showErrors = true
        session.saveOnboardingDraft(draft)
        return goalError == nil
    }

    /// When the member comes back from step 2, show what is saved on the session.
    func reload(from session: SessionStore) {
        draft = session.onboardingDraft
    }
}

// MARK: - Onboarding step 2

/// The second onboarding step: the experience level. It also finishes the onboarding.
@MainActor
@Observable
final class ExperienceLevelViewModel {
    private(set) var selected: ExperienceLevel?
    private(set) var showErrors = false

    private(set) var isSaving = false
    private(set) var saveError: String? = nil

    static let selectLevelMessage = "Select an experience level to continue."

    init(selected: ExperienceLevel?) {
        self.selected = selected
    }

    /// The message shown when no level is chosen.
    var levelError: String? {
        guard showErrors else { return nil }
        return selected == nil ? "Select a level" : nil
    }

    /// Step 1 must have a goal (only possible to miss when a screen is opened directly from the Developer menu).
    func missingGoalError(session: SessionStore) -> String? {
        guard showErrors else { return nil }
        return session.onboardingDraft.goal == nil ? "Choose a primary fitness goal in step 1 first." : nil
    }

    /// Saves the chosen level in the draft.
    func select(_ level: ExperienceLevel, session: SessionStore) {
        selected = level
        var draft = session.onboardingDraft
        draft.experience = level
        session.saveOnboardingDraft(draft)
    }

    /// The short explanation under each level.
    static func detail(for level: ExperienceLevel) -> String {
        switch level {
        case .beginner: return "Learning the basics"
        case .intermediate: return "Train regularly"
        case .advanced: return "Structured training"
        }
    }

    /// "Build strength • 3 sessions/week"
    static func planLine(_ draft: OnboardingDraft) -> String {
        let goal = draft.goal?.title ?? "No goal chosen"
        let sessions = draft.weeklyTarget == 1 ? "1 session/week" : "\(draft.weeklyTarget) sessions/week"
        return "\(goal) • \(sessions)"
    }

    /// "Hydration and sleep priorities"
    static func prioritiesLine(_ draft: OnboardingDraft) -> String {
        let names = WellnessPriority.allCases.filter { draft.priorities.contains($0) }.map(\.title)
        switch names.count {
        case 0: return "No wellness priorities (optional)"
        case 1: return "\(names[0]) priority"
        default:
            let head = names.dropLast().joined(separator: ", ")
            return "\(head) and \(names.last!.lowercased()) priorities"
        }
    }

    /// Saves the profile and signs the new member in. Returns false (and shows "Select a level") without a level,
    /// or if step 1 is somehow incomplete.
    func complete(session: SessionStore, profile: ProfileStore) async -> Bool {
        showErrors = true
        saveError = nil
        guard !isSaving, let level = selected, let goal = session.onboardingDraft.goal else { return false }
        if Persistence.isOnline && !session.isSignedIn {
            isSaving = true
            defer { isSaving = false }
            do {
                try await session.finishOnboardingOnline(goal: goal, experience: level)
                return true
            } catch {
                saveError = error.localizedDescription
                return false
            }
        }
        let draft = session.onboardingDraft
        profile.applyOnboarding(displayName: session.pendingDisplayName,
                                email: session.pendingEmail,
                                goal: goal,
                                weeklyTarget: draft.weeklyTarget,
                                priorities: draft.priorities,
                                experience: level)
        session.completeOnboarding()
        return true
    }
}
