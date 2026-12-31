import Foundation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Online accounts: Firebase Authentication + the account documents.        │
// │ OWNER: Ali Hussain (Account, Profile & Analytics)                        │
// │                                                                          │
// │ users/{uid}           private: email, goal, level, target, onboarding    │
// │ publicProfiles/{uid}  what other members can see                         │
// └──────────────────────────────────────────────────────────────────────────┘

/// users/{uid}
struct AccountDocument: Codable, Equatable {
    var displayName: String
    var username = ""
    var email: String
    var bio = ""
    var fitnessGoal: FitnessGoal = .stayActive
    var experience: ExperienceLevel = .beginner
    var weeklyTarget = 3
    var wellnessPriorities: Set<WellnessPriority> = []
    var avatarSymbol: String?
    var avatarURL: URL?
    var onboardingComplete = false
    var joinedDate = Date()
    /// A copy for the admin's account list, written only by set-role.mjs. Permissions never depend on it.
    var role: UserRole?

    /// The saved account as the profile that the screens use.
    var profile: UserProfile {
        UserProfile(displayName: displayName, username: username, email: email, bio: bio, fitnessGoal: fitnessGoal,
                    experience: experience, weeklyTarget: weeklyTarget, wellnessPriorities: wellnessPriorities,
                    avatarSymbol: avatarSymbol, avatarURL: avatarURL)
    }

    /// Copies an edited profile back into the saved account.
    mutating func apply(_ profile: UserProfile) {
        displayName = profile.displayName
        username = profile.username
        bio = profile.bio
        fitnessGoal = profile.fitnessGoal
        experience = profile.experience
        weeklyTarget = profile.weeklyTarget
        wellnessPriorities = profile.wellnessPriorities
        avatarSymbol = profile.avatarSymbol
        avatarURL = profile.avatarURL
    }
}

/// publicProfiles/{uid}. Private accounts share only their name and photo.
struct PublicProfile: Codable, Equatable {
    var displayName: String
    var username = ""
    var bio = ""
    var avatarSymbol: String?
    var avatarURL: URL?
    var visibility: ProfileVisibility = .friends
    /// Ids of earned badges.
    var badges: [String] = []
    var joinedDate = Date()
    /// Set only by set-role.mjs, so members can recognise a real coach or advisor.
    var staffRole: UserRole?
}

/// The connection to Firebase login and to the account documents.
@MainActor
final class OnlineAccounts {
    let auth: AuthService
    let database: CloudDatabase
    /// Loads the person's data and then shows their dashboard. Set by AppModel.
    var open: ((AuthUser, UserRole, AccountDocument) async -> Void)?
    /// Stops all listeners and clears the previous person's data. Set by AppModel.
    var close: (() -> Void)?
    /// Deletes every document this person owns. Set by AppModel.
    var deleteData: (() async throws -> Void)?

    /// Remembers the login service and the database.
    init(auth: AuthService, database: CloudDatabase) {
        self.auth = auth
        self.database = database
    }

    func account(of user: AuthUser) async throws -> AccountDocument? {
        try await database.fetchValue(AccountDocument.self, at: "users/\(user.uid)")
    }

    /// Creates or repairs the two account documents.
    func write(_ account: AccountDocument, uid: String, isNew: Bool) async throws {
        var writes: [CloudWrite] = []
        if let fields = CloudCoder.encode(account) { writes.append(.set("users/\(uid)", fields)) }
        let profile = PublicProfile(displayName: account.displayName, avatarSymbol: account.avatarSymbol,
                                    avatarURL: account.avatarURL, joinedDate: account.joinedDate)
        if isNew, let fields = CloudCoder.encode(profile) { writes.append(.set("publicProfiles/\(uid)", fields)) }
        try await database.commit(writes)
    }
}

/// The online versions of login, sign-up and the account changes.
extension SessionStore {

    // MARK: Launch

    /// Firebase remembers the login. Opens the app for that person, or shows Welcome.
    @MainActor
    func restoreOnline() async {
        guard let online, let user = online.auth.currentUser else {
            phase = .signedOut
            return
        }
        do {
            if try await enter(user) == .needsOnboarding {
                // Setup was never finished: they log in again and continue there.
                signOutOnline()
                phase = .signedOut
            }
        } catch {
            signOutOnline()
            phase = .signedOut
        }
    }

    // MARK: Log in / sign up

    /// Signs in and loads the account. If loading fails, the user is signed out again.
    @MainActor
    func logInOnline(email: String, password: String) async throws -> LoginViewModel.Outcome {
        guard let online else { throw AuthFailure.unknown }
        let user = try await online.auth.signIn(email: Self.normalise(email), password: password)
        do {
            return try await enter(user)
        } catch {
            try? online.auth.signOut()
            throw (error as? AuthFailure) ?? AuthFailure.unknown
        }
    }

    /// Always a member account. Onboarding comes next.
    @MainActor
    func signUpOnline(displayName: String, email: String, password: String) async throws {
        guard let online else { throw AuthFailure.unknown }
        let name = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = Self.normalise(email)
        let user: AuthUser
        if let current = online.auth.currentUser, current.email == key, pendingEmail == key {
            // Came back from onboarding and submitted the form again: same account, new details.
            try await online.auth.changePassword(to: password)
            user = current
        } else {
            user = try await online.auth.signUp(email: key, password: password)
        }
        try await online.write(AccountDocument(displayName: name, email: key), uid: user.uid, isNew: true)
        beginOnboarding(displayName: name, email: key)
    }

    /// "Complete Setup": saves the answers and opens the app.
    @MainActor
    func finishOnboardingOnline(goal: FitnessGoal, experience: ExperienceLevel) async throws {
        guard let online, let user = online.auth.currentUser else { throw AuthFailure.unknown }
        var account = try await online.account(of: user)
            ?? AccountDocument(displayName: pendingDisplayName ?? "Member", email: user.email)
        account.fitnessGoal = goal
        account.experience = experience
        account.weeklyTarget = max(1, onboardingDraft.weeklyTarget)
        account.wellnessPriorities = onboardingDraft.priorities
        account.onboardingComplete = true
        try await online.write(account, uid: user.uid, isNew: false)
        _ = try await enter(user)
    }

    /// Finds the role and the account, then opens the app.
    @MainActor
    private func enter(_ user: AuthUser) async throws -> LoginViewModel.Outcome {
        guard let online else { throw AuthFailure.unknown }
        let role: UserRole
        // A new role shows up after a refresh. Offline, the last known one is used; the server checks it anyway.
        if let fresh = try? await online.auth.role(refresh: true) { role = fresh } else {
            role = try await online.auth.role(refresh: false)
        }

        var account: AccountDocument
        if let saved = try await online.account(of: user) {
            account = saved
            if account.email != user.email {   // the member confirmed a new address
                account.email = user.email
                try? await online.write(account, uid: user.uid, isNew: false)
            }
        } else {
            let name = user.email.split(separator: "@").first.map(String.init) ?? "Member"
            account = AccountDocument(displayName: name, email: user.email, onboardingComplete: role != .member)
            try await online.write(account, uid: user.uid, isNew: true)
        }
        if role == .member && !account.onboardingComplete {
            beginOnboarding(displayName: account.displayName, email: user.email)
            return .needsOnboarding
        }

        needsOnboarding = false
        pendingDisplayName = nil
        pendingEmail = nil
        onboardingDraft = OnboardingDraft()
        currentEmail = user.email
        staffName = account.displayName
        phase = .loading
        await online.open?(user, role, account)
        // They may have logged out while the data was loading.
        if online.auth.currentUser == user { phase = .ready(role) }
        return .signedIn(role)
    }

    /// The Firebase part of `signOut()`.
    func signOutOnline() {
        MainActor.assumeIsolated {
            online?.close?()
            try? online?.auth.signOut()
        }
    }

    // MARK: Account changes

    /// Checks the current password before an important change.
    @MainActor
    private func confirm(_ password: String) async throws -> OnlineAccounts {
        guard let online else { throw AuthFailure.unknown }
        do { try await online.auth.checkPassword(password) }
        catch AuthFailure.wrongCredentials { throw AccountError.wrongPassword }
        return online
    }

    @MainActor
    func checkPasswordOnline(_ password: String) async throws { _ = try await confirm(password) }

    /// Firebase emails a link to the new address; the change happens when it is opened.
    @MainActor
    func changeEmailOnline(to newEmail: String, password: String) async throws {
        let key = Self.normalise(newEmail)
        guard AuthValidation.isValidEmail(key) else { throw AccountError.invalidEmail }
        guard key != currentEmail else { throw AccountError.sameEmail }
        let online = try await confirm(password)
        do { try await online.auth.requestEmailChange(to: key) }
        catch AuthFailure.emailTaken { throw AccountError.emailTaken }
    }

    /// Checks the new password and changes it in Firebase.
    @MainActor
    func changePasswordOnline(current: String, new: String) async throws {
        if let problem = AuthValidation.passwordProblem(new, email: currentEmail ?? "") { throw AccountError.weakPassword(problem) }
        guard new != current else { throw AccountError.samePassword }
        try await confirm(current).auth.changePassword(to: new)
    }

    /// Removes the data first (the rules need the login for that), then the login itself.
    @MainActor
    func deleteAccountOnline(password: String) async throws {
        let online = try await confirm(password)
        try await online.deleteData?()
        try await online.auth.deleteUser()
        Persistence.resetAll()
        signOut()
    }
}
