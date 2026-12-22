import Foundation
import Observation

// View models for Account (Sprint 4): change email, change password, delete account.
// OWNER: Ali Hussain
// SessionStore checks the current password and applies the rules again.

@MainActor
@Observable
final class ChangeEmailViewModel {
    var newEmail = ""
    var password = ""
    private(set) var error: String?
    private(set) var isDone = false

    func save(session: SessionStore, profile: ProfileStore) {
        do {
            try session.changeEmail(to: newEmail, password: password)
            var updated = profile.profile
            updated.email = session.currentEmail ?? updated.email
            profile.save(updated)
            error = nil
            isDone = true
        } catch {
            self.error = error.localizedDescription
        }
        password = ""
    }
}

@MainActor
@Observable
final class ChangePasswordViewModel {
    var current = ""
    var new = ""
    var confirm = ""
    private(set) var error: String?
    private(set) var isDone = false

    func save(session: SessionStore) {
        guard new == confirm else {
            error = "The new passwords do not match."
            return
        }
        do {
            try session.changePassword(current: current, new: new)
            error = nil
            isDone = true
            current = ""
            new = ""
            confirm = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}

@MainActor
@Observable
final class DeleteAccountViewModel {
    var password = ""
    private(set) var error: String?
    private(set) var isConfirming = false

    /// Checks the password first, then asks for the final confirmation. Nothing is deleted here.
    func review(session: SessionStore) {
        do {
            try session.checkPassword(password)
            error = nil
            isConfirming = true
        } catch {
            self.error = error.localizedDescription
        }
    }

    func cancel() { isConfirming = false }

    func delete(session: SessionStore) {
        isConfirming = false
        do { try session.deleteAccount(password: password) } catch { self.error = error.localizedDescription }
    }
}
