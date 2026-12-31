import Foundation
import Observation
import CryptoKit

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ SessionStore — who is signed in, and as which role.                      │
// │ OWNER: Ali Hussain (Account, Profile & Analytics, folders 01 + 12).     │
// │                                                                          │
// │ Online: Firebase Authentication (see SessionStore+Online.swift).         │
// │ Demo mode (no Firebase config in the build): members created with Sign   │
// │ Up are saved on the device with a salted SHA-256 hash of the password.   │
// │ Public sign-up can ONLY create a member. Staff roles are given by the    │
// │ project owner (backend/scripts/set-role.mjs), never by the app.          │
// └──────────────────────────────────────────────────────────────────────────┘

/// Demo mode accounts, one per role. They do not exist online.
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

/// The result of trying to create an account.
enum RegistrationResult: Equatable {
    case created
    case emailTaken
    case invalidInput
}

/// Knows who is signed in and which part of the app to show.
@Observable
final class SessionStore {

    /// Where the user is now: loading, signed out, or inside the app with a role.
    enum Phase: Equatable {
        case signedOut
        /// Online only: signed in, and the first data is on its way.
        case loading
        case ready(UserRole)
    }

    var phase: Phase = .signedOut

    /// True for accounts created through Sign Up that still need the 2-step onboarding.
    var needsOnboarding = false

    /// Step 1 and step 2 of onboarding write here.
    var onboardingDraft = OnboardingDraft()

    /// The account being set up (Sign Up → onboarding), so "Complete Setup" can fill in the profile.
    var pendingDisplayName: String? = nil
    var pendingEmail: String? = nil

    /// Email of the signed-in account (nil in bypass mode).
    var currentEmail: String? = nil

    /// Set by AppModel when the app is connected to Firebase. nil = demo mode.
    @ObservationIgnored var online: OnlineAccounts?
    /// The signed-in person's name, used on feedback and moderation decisions.
    var staffName: String?
    /// The same, with the demo account's name when the app is not online.
    var nameForMembers: String {
        staffName ?? role.flatMap { DemoAccount.account(for: $0)?.displayName } ?? "WellTogether team"
    }

    private(set) var registeredMembers: [RegisteredMember] = []

    /// Set once after Delete Account. WellTogetherApp then rebuilds every store.
    var accountWasDeleted = false

    private static let accountsKey = "auth.accounts"
    /// Only the email is saved. The role is looked up again at launch, so editing saved data can't raise it.
    private static let signedInKey = "auth.signedInEmail"

    /// Online, Firebase decides if the user is signed in. In demo mode the last session is restored.
    init() {
        registeredMembers = Persistence.load([RegisteredMember].self, key: Self.accountsKey) ?? []
        if Persistence.isOnline {
            phase = .loading   // AppModel.start() decides once Firebase is ready
        } else if AppConfig.bypassAuth {
            phase = .ready(AppConfig.debugRole)
        } else {
            restoreSession()
        }
    }

    /// The role of the signed-in user, or nil.
    var role: UserRole? {
        if case .ready(let role) = phase { return role }
        return nil
    }

    var isSignedIn: Bool { role != nil }

    /// Stays logged in between launches, until Log Out.
    private func restoreSession() {
        guard let email = Persistence.load(String.self, key: Self.signedInKey) else { return }
        if let demo = DemoAccount.find(email: email) {
            currentEmail = Self.normalise(email)
            phase = .ready(demo.role)
        } else if registeredMembers.contains(where: { $0.email == email && $0.onboardingComplete }) {
            currentEmail = email
            phase = .ready(.member)
        } else {
            Persistence.remove(key: Self.signedInKey)
        }
    }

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

    /// True when a demo account or a saved account already uses this email.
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
        guard !name.isEmpty, AuthValidation.isValidEmail(key), AuthValidation.passwordProblem(password, email: key) == nil else {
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
        if Persistence.isOnline { signOutOnline() }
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
        let key = Self.normalise(email)
        currentEmail = key
        Persistence.save(key, key: Self.signedInKey)
        signIn(as: role)
    }

    /// Called by "Complete Setup" at the end of onboarding.
    func completeOnboarding() {
        if let email = pendingEmail, let index = registeredMembers.firstIndex(where: { $0.email == email }) {
            registeredMembers[index].onboardingComplete = true
            Persistence.save(registeredMembers, key: Self.accountsKey)
        }
        currentEmail = pendingEmail ?? currentEmail
        if let currentEmail { Persistence.save(currentEmail, key: Self.signedInKey) }
        needsOnboarding = false
        pendingDisplayName = nil
        pendingEmail = nil
        onboardingDraft = OnboardingDraft()
        phase = .ready(.member)
    }

    /// Signs out and returns to the Welcome screen.
    func signOut() {
        if Persistence.isOnline { signOutOnline() }
        staffName = nil
        needsOnboarding = false
        currentEmail = nil
        Persistence.remove(key: Self.signedInKey)
        phase = .signedOut
    }

    // MARK: Account changes (each one asks for the current password again)

    /// True for accounts made with Sign Up. The shared demo accounts can't be changed or deleted.
    var canManageAccount: Bool { Persistence.isOnline || ownAccountIndex != nil }

    /// Where the signed-in account is in the saved list. Demo mode only.
    private var ownAccountIndex: Int? {
        guard let currentEmail else { return nil }
        return registeredMembers.firstIndex { $0.email == currentEmail }
    }

    /// Finds the account and checks its password.
    private func verifiedAccountIndex(password: String) throws -> Int {
        guard let index = ownAccountIndex else { throw AccountError.notAvailable }
        let member = registeredMembers[index]
        guard Self.hash(password, salt: member.salt) == member.passwordHash else { throw AccountError.wrongPassword }
        return index
    }

    /// Changes the email in demo mode, after checking the password and the new address.
    func changeEmail(to newEmail: String, password: String) throws {
        let index = try verifiedAccountIndex(password: password)
        let key = Self.normalise(newEmail)
        guard AuthValidation.isValidEmail(key) else { throw AccountError.invalidEmail }
        guard key != registeredMembers[index].email else { throw AccountError.sameEmail }
        guard !isEmailTaken(key) else { throw AccountError.emailTaken }
        registeredMembers[index].email = key
        Persistence.save(registeredMembers, key: Self.accountsKey)
        currentEmail = key
        Persistence.save(key, key: Self.signedInKey)
    }

    /// Changes the password in demo mode. A new salt is made each time.
    func changePassword(current: String, new: String) throws {
        let index = try verifiedAccountIndex(password: current)
        if let problem = AuthValidation.passwordProblem(new, email: registeredMembers[index].email) {
            throw AccountError.weakPassword(problem)
        }
        guard new != current else { throw AccountError.samePassword }
        let salt = UUID().uuidString
        registeredMembers[index].salt = salt
        registeredMembers[index].passwordHash = Self.hash(new, salt: salt)
        Persistence.save(registeredMembers, key: Self.accountsKey)
    }

    func checkPassword(_ password: String) throws {
        _ = try verifiedAccountIndex(password: password)
    }

    /// Deletes the account and everything saved on this device. Other sign-ups and moderation records stay.
    func deleteAccount(password: String) throws {
        let index = try verifiedAccountIndex(password: password)
        registeredMembers.remove(at: index)
        Persistence.save(registeredMembers, key: Self.accountsKey)
        Persistence.resetAll(keeping: [Self.accountsKey, "moderation.v1"])
        signOut()
        accountWasDeleted = true
    }

    // MARK: Helpers

    static func normalise(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// Turns a password into a hash, so the real password is never saved.
    private static func hash(_ password: String, salt: String) -> String {
        let digest = SHA256.hash(data: Data((salt + password).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

/// Every way an account change can fail.
enum AccountError: LocalizedError, Equatable {
    case notAvailable, wrongPassword, invalidEmail, sameEmail, emailTaken, samePassword
    case weakPassword(String)

    /// The message shown to the user for each failure.
    var errorDescription: String? {
        switch self {
        case .notAvailable: return "Demo accounts can't be changed. Sign up for your own account first."
        case .wrongPassword: return "Your current password is not correct."
        case .invalidEmail: return "Enter a valid email address."
        case .sameEmail: return "That is already your email address."
        case .emailTaken: return "That email address can't be used. Try a different one."
        case .samePassword: return "Choose a password that is different from the current one."
        case .weakPassword(let problem): return problem
        }
    }
}

/// Validation rules shared by Login, Sign Up and Forgot Password.
enum AuthValidation {
    static let minPasswordLength = 8
    static let passwordHint = "At least 8 characters, with a letter and a number"

    private static let commonPasswords: Set<String> = [
        "password1", "password12", "password123", "passw0rd", "welcome1", "welcome123", "qwerty123", "abc12345",
        "abcd1234", "iloveyou1", "letmein1", "admin123", "football1", "welltogether1", "1q2w3e4r", "a1234567",
    ]

    /// What is wrong with a new password, or nil when it is fine. Existing passwords are not affected.
    static func passwordProblem(_ password: String, email: String = "") -> String? {
        if password.count < minPasswordLength { return "Use at least \(minPasswordLength) characters." }
        if !password.contains(where: \.isLetter) { return "Add at least one letter." }
        if !password.contains(where: \.isNumber) { return "Add at least one number." }
        let lower = password.lowercased()
        if commonPasswords.contains(lower) { return "This password is too common. Choose another one." }
        let name = email.lowercased().split(separator: "@").first.map(String.init) ?? ""
        if name.count >= 4 && lower.contains(name) { return "Don't use your email address in your password." }
        return nil
    }

    /// A simple check of the email's shape: name@site.com.
    static func isValidEmail(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(of: #"^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$"#, options: .regularExpression) != nil
    }
}
