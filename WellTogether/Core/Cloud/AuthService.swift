import Foundation

/// Sign-in operations. `FirebaseAuthService` is the real one.
@MainActor
protocol AuthService: AnyObject {
    var currentUser: AuthUser? { get }

    func signIn(email: String, password: String) async throws -> AuthUser
    func signUp(email: String, password: String) async throws -> AuthUser
    /// The role an admin gave this account. Members can't change it.
    func role(refresh: Bool) async throws -> UserRole
    func sendPasswordReset(email: String) async throws
    func signOut() throws

    /// Each of these checks the current password first.
    func checkPassword(_ password: String) async throws
    func changePassword(to new: String) async throws
    /// Sends a link to the new address. The email changes when the link is opened.
    func requestEmailChange(to email: String) async throws
    func deleteUser() async throws
}

/// The signed-in Firebase user, with only the details the app needs.
struct AuthUser: Equatable, Sendable {
    let uid: String
    let email: String
}

/// Every way a login or sign-up can fail, in the app's own words.
enum AuthFailure: LocalizedError, Equatable {
    /// Wrong password or no such account. Never says which.
    case wrongCredentials
    case emailTaken
    case weakPassword
    case tooManyAttempts
    case offline
    case notSetUp
    case unknown

    /// The message shown to the user for each failure.
    var errorDescription: String? {
        switch self {
        case .wrongCredentials: return "Incorrect email or password. Please try again."
        case .emailTaken: return "An account with this email already exists. Try logging in."
        case .weakPassword: return "Choose a stronger password."
        case .tooManyAttempts: return "Too many attempts. Wait a few minutes and try again."
        case .offline: return "You appear to be offline. Check your connection and try again."
        case .notSetUp: return "Email login isn't turned on for this project yet."
        case .unknown: return "Something went wrong. Please try again."
        }
    }
}
