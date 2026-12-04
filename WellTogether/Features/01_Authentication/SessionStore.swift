import Foundation
import Observation
import CryptoKit

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ SessionStore — who is signed in, and as which role.                      │
// │ OWNER: Sayed Hadi (Feature 1). Foundation written by Ali; extend freely. │
// │                                                                          │
// │ Demo mode only: no backend, no Firebase. Members created with Sign Up    │
// │ are saved on the device (`wt.auth.accounts`) with a salted SHA-256 hash  │
// │ of the password — the password itself is never stored.                   │
// │ Public sign-up can ONLY create a member. Staff roles come from the four  │
// │ fixed demo accounts (later: assigned by an admin on the backend).        │
// └──────────────────────────────────────────────────────────────────────────┘

/// Demo accounts (there is no backend yet). One per role.
struct DemoAccount {
    let email: String
    let password: String
    let role: UserRole
    let displayName: String

    static let all: [DemoAccount] = [
        DemoAccount(email: "member@welltogether.app",  password: "welltogether", role: .member,       displayName: "Alex"),
        DemoAccount(email: "coach@welltogether.app",   password: "welltogether", role: .fitnessCoach, displayName: "Coach Rana"),
        DemoAccount(email: "advisor@welltogether.app", password: "welltogether", role: .advisor,      displayName: "Advisor Dana"),
        DemoAccount(email: "admin@welltogether.app",   password: "welltogether", role: .admin,        displayName: "Admin Yusuf"),
    ]

    static func find(email: String) -> DemoAccount? {
        all.first { $0.email.lowercased() == email.trimmingCharacters(in: .whitespaces).lowercased() }
    }

    /// The demo account for a role (used by the Login screen's role preview chips).
    static func account(for role: UserRole) -> DemoAccount? {
        all.first { $0.role == role }
    }
}

/// A member created through Sign Up (demo mode). Always a member — there is no role field on purpose.
struct RegisteredMember: Codable, Hashable {
    var email: String
    var displayName: String
    var salt: String
    var passwordHash: String
    var createdAt: Date
    var onboardingComplete: Bool = false
}

/// The choices made during onboarding. Kept on the session so Back between the two steps never loses them.
struct OnboardingDraft: Equatable {
    var goal: FitnessGoal? = nil
    var weeklyTarget: Int = 3
    var priorities: Set<WellnessPriority> = []
    var experience: ExperienceLevel? = nil
}

enum RegistrationResult: Equatable {
    case created
    case emailTaken
    case invalidInput
}

@Observable
final class SessionStore {

    enum Phase: Equatable {
        case signedOut
        case ready(UserRole)
    }

    var phase: Phase = .signedOut

    /// True for accounts created through Sign Up that still need the 2-step onboarding.
    var needsOnboarding = false

    /// Step 1 and step 2 of onboarding write here.
    var onboardingDraft = OnboardingDraft()

    /// The account being set up (Sign Up → onboarding), so "Complete Setup" can fill in the profile.
    private(set) var pendingDisplayName: String? = nil
    private(set) var pendingEmail: String? = nil

    /// Email of the signed-in account (nil in bypass mode).
    private(set) var currentEmail: String? = nil

    private(set) var registeredMembers: [RegisteredMember] = []

    private static let accountsKey = "auth.accounts"

    init() {
        registeredMembers = Persistence.load([RegisteredMember].self, key: Self.accountsKey) ?? []
        if AppConfig.bypassAuth {
            phase = .ready(AppConfig.debugRole)
        }
    }

    var role: UserRole? {
        if case .ready(let role) = phase { return role }
        return nil
    }

    var isSignedIn: Bool { role != nil }

    // MARK: Auth actions

    /// Checks a demo account or a member created with Sign Up. Returns the assigned role if the credentials are right.
    /// Never says WHICH part was wrong — the Login screen shows one neutral message.
    func authenticate(email: String, password: String) -> UserRole? {
        let key = Self.normalise(email)
        if let account = DemoAccount.find(email: key) {
            return account.password == password ? account.role : nil
        }
        guard let member = registeredMembers.first(where: { $0.email == key }),
              Self.hash(password, salt: member.salt) == member.passwordHash else { return nil }
        return .member
    }

    /// The registered (Sign Up) member for this email, if any. Used after a successful `authenticate`.
    func registeredMember(email: String) -> RegisteredMember? {
        let key = Self.normalise(email)
        return registeredMembers.first { $0.email == key }
    }

    func isEmailTaken(_ email: String) -> Bool {
        let key = Self.normalise(email)
        return DemoAccount.find(email: key) != nil || registeredMembers.contains { $0.email == key }
    }

    /// Public sign-up. ALWAYS creates a member — there is no way to pass a role.
    /// On success the member is NOT signed in yet: onboarding runs first (`needsOnboarding = true`).
    @discardableResult
    func registerDemoMember(displayName: String, email: String, password: String) -> RegistrationResult {
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.normalise(email)
        guard !name.isEmpty, AuthValidation.isValidEmail(key), password.count >= AuthValidation.minPasswordLength else {
            return .invalidInput
        }
        // The member went Back from onboarding to Sign Up and submitted again: update that same unfinished
        // sign-up instead of calling it a duplicate. Finished accounts can never be overwritten.
        if pendingEmail == key, let index = registeredMembers.firstIndex(where: { $0.email == key && !$0.onboardingComplete }) {
            let salt = UUID().uuidString
            registeredMembers[index].displayName = name
            registeredMembers[index].salt = salt
            registeredMembers[index].passwordHash = Self.hash(password, salt: salt)
            Persistence.save(registeredMembers, key: Self.accountsKey)
            pendingDisplayName = name
            needsOnboarding = true
            return .created
        }
        guard !isEmailTaken(key) else { return .emailTaken }

        let salt = UUID().uuidString
        registeredMembers.append(RegisteredMember(email: key, displayName: name, salt: salt,
                                                  passwordHash: Self.hash(password, salt: salt), createdAt: Date()))
        Persistence.save(registeredMembers, key: Self.accountsKey)
        beginOnboarding(displayName: name, email: key)
        return .created
    }

    /// Starts the 2-step onboarding for a member account (new, or one that never finished it).
    func beginOnboarding(displayName: String, email: String) {
        pendingDisplayName = displayName
        pendingEmail = Self.normalise(email)
        onboardingDraft = OnboardingDraft()
        needsOnboarding = true
    }

    func saveOnboardingDraft(_ draft: OnboardingDraft) {
        onboardingDraft = draft
    }

    /// "Cancel setup" — leaves onboarding without signing in. The account still exists and
    /// onboarding starts again the next time it logs in.
    func cancelOnboarding() {
        needsOnboarding = false
        onboardingDraft = OnboardingDraft()
        pendingDisplayName = nil
        pendingEmail = nil
    }

    /// Routes the user to the dashboard for `role`.
    func signIn(as role: UserRole) {
        needsOnboarding = false
        phase = .ready(role)
    }

    /// Signs in a verified account and remembers its email.
    func signIn(as role: UserRole, email: String) {
        currentEmail = Self.normalise(email)
        signIn(as: role)
    }

    /// Called by "Complete Setup" at the end of onboarding.
    func completeOnboarding() {
        if let email = pendingEmail, let index = registeredMembers.firstIndex(where: { $0.email == email }) {
            registeredMembers[index].onboardingComplete = true
            Persistence.save(registeredMembers, key: Self.accountsKey)
        }
        currentEmail = pendingEmail ?? currentEmail
        needsOnboarding = false
        pendingDisplayName = nil
        pendingEmail = nil
        onboardingDraft = OnboardingDraft()
        phase = .ready(.member)
    }

    func signOut() {
        needsOnboarding = false
        currentEmail = nil
        phase = .signedOut
    }

    // MARK: Helpers

    static func normalise(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func hash(_ password: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data((salt + password).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

/// Validation rules shared by Login, Sign Up and Forgot Password.
enum AuthValidation {
    static let minPasswordLength = 8

    static func isValidEmail(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(of: #"^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$"#, options: .regularExpression) != nil
    }
}
