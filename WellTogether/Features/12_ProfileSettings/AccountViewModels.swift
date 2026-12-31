import Foundation
import Observation

// View models for Account: change email, change password, delete account.
// OWNER: Ali Hussain
// SessionStore checks the current password and applies the rules again.

/// The form for a new email.
@MainActor
@Observable
final class ChangeEmailViewModel {
    var newEmail = ""
    var password = ""
    private(set) var error: String?
    private(set) var isSaving = false
    /// What to tell the member once it worked.
    private(set) var doneMessage: String?

    var isDone: Bool { doneMessage != nil }

    /// Changes the email and shows the result.
    func save(session: SessionStore, profile: ProfileStore) async {
        guard !isSaving else { return }
        isSaving = true
        error = nil
        do {
            if Persistence.isOnline {
                try await session.changeEmailOnline(to: newEmail, password: password)
                doneMessage = "We sent a link to \(SessionStore.normalise(newEmail)). Open it to confirm, then log in with the new address."
            } else {
                try session.changeEmail(to: newEmail, password: password)
                var updated = profile.profile
                updated.email = session.currentEmail ?? updated.email
                profile.save(updated)
                doneMessage = "Saved. Log in with \(updated.email) from now on."
            }
        } catch {
            self.error = error.localizedDescription
        }
        password = ""
        isSaving = false
    }
}

/// The form for a new password.
@MainActor
@Observable
final class ChangePasswordViewModel {
    var current = ""
    var new = ""
    var confirm = ""
    private(set) var error: String?
    private(set) var isSaving = false
    private(set) var isDone = false

    /// Checks that both new passwords match, then changes it.
    func save(session: SessionStore) async {
        guard !isSaving else { return }
        guard new == confirm else {
            error = "The new passwords do not match."
            return
        }
        isSaving = true
        error = nil
        do {
            if Persistence.isOnline {
                try await session.changePasswordOnline(current: current, new: new)
            } else {
                try session.changePassword(current: current, new: new)
            }
            isDone = true
            current = ""
            new = ""
            confirm = ""
        } catch {
            self.error = error.localizedDescription
        }
        isSaving = false
    }
}

/// The form for deleting the account.
@MainActor
@Observable
final class DeleteAccountViewModel {
    var password = ""
    private(set) var error: String?
    private(set) var isWorking = false
    private(set) var isConfirming = false

    /// Checks the password first, then asks for the final confirmation. Nothing is deleted here.
    func review(session: SessionStore) async {
        await run {
            if Persistence.isOnline {
                try await session.checkPasswordOnline(self.password)
            } else {
                try session.checkPassword(self.password)
            }
            self.isConfirming = true
        }
    }

    func cancel() { isConfirming = false }

    /// Deletes the account and its data after the member confirms.
    func delete(session: SessionStore) async {
        isConfirming = false
        await run {
            if Persistence.isOnline {
                try await session.deleteAccountOnline(password: self.password)
            } else {
                try session.deleteAccount(password: self.password)
            }
        }
    }

    /// Runs one task at a time and shows its error.
    private func run(_ work: () async throws -> Void) async {
        guard !isWorking else { return }
        isWorking = true
        error = nil
        do { try await work() } catch { self.error = error.localizedDescription }
        isWorking = false
    }
}
