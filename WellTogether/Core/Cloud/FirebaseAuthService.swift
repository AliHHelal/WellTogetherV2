import Foundation
import FirebaseAuth

/// Email and password sign-in with Firebase Authentication. Firebase keeps the session on the device.
@MainActor
final class FirebaseAuthService: AuthService {

    var currentUser: AuthUser? { Auth.auth().currentUser.map(Self.user) }

    /// Signs in with email and password.
    func signIn(email: String, password: String) async throws -> AuthUser {
        do { return Self.user(try await Auth.auth().signIn(withEmail: email, password: password).user) }
        catch { throw Self.failure(error) }
    }

    /// Creates a new account and signs it in.
    func signUp(email: String, password: String) async throws -> AuthUser {
        do { return Self.user(try await Auth.auth().createUser(withEmail: email, password: password).user) }
        catch { throw Self.failure(error) }
    }

    /// Reads the role from the login token. No role means a normal member.
    func role(refresh: Bool) async throws -> UserRole {
        guard let user = Auth.auth().currentUser else { return .member }
        do {
            let token = try await user.getIDTokenResult(forcingRefresh: refresh)
            return (token.claims["role"] as? String).flatMap(UserRole.init(rawValue:)) ?? .member
        } catch { throw Self.failure(error) }
    }

    /// Sends the reset email.
    func sendPasswordReset(email: String) async throws {
        do { try await Auth.auth().sendPasswordReset(withEmail: email) }
        catch {
            let failure = Self.failure(error)
            if failure != .wrongCredentials { throw failure }   // never reveal that an address has no account
        }
    }

    func signOut() throws { try Auth.auth().signOut() }

    /// Asks Firebase to check the password again before an important change.
    func checkPassword(_ password: String) async throws {
        guard let user = Auth.auth().currentUser, let email = user.email else { throw AuthFailure.unknown }
        do { _ = try await user.reauthenticate(with: EmailAuthProvider.credential(withEmail: email, password: password)) }
        catch { throw Self.failure(error) }
    }

    func changePassword(to new: String) async throws {
        do { try await Auth.auth().currentUser?.updatePassword(to: new) } catch { throw Self.failure(error) }
    }

    /// Sends a link to the new address. The email changes after the user opens it.
    func requestEmailChange(to email: String) async throws {
        do { try await Auth.auth().currentUser?.sendEmailVerification(beforeUpdatingEmail: email) }
        catch { throw Self.failure(error) }
    }

    func deleteUser() async throws {
        do { try await Auth.auth().currentUser?.delete() } catch { throw Self.failure(error) }
    }

    private static func user(_ user: User) -> AuthUser {
        AuthUser(uid: user.uid, email: (user.email ?? "").lowercased())
    }

    /// Translates Firebase's error codes into the app's own errors.
    private static func failure(_ error: Error) -> AuthFailure {
        guard let code = AuthErrorCode(rawValue: (error as NSError).code) else { return .unknown }
        switch code {
        case .wrongPassword, .invalidCredential, .userNotFound, .invalidEmail, .userDisabled: return .wrongCredentials
        case .emailAlreadyInUse: return .emailTaken
        case .weakPassword: return .weakPassword
        case .tooManyRequests: return .tooManyAttempts
        case .networkError: return .offline
        case .operationNotAllowed: return .notSetUp
        default: return .unknown
        }
    }
}
