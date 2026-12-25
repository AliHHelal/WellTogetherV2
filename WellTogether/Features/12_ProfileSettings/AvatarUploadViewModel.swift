import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ AvatarUploadViewModel — Edit Profile's "choose a photo" flow.            │
// │ OWNER: Ali Hussain (Feature 12)                                          │
// │                                                                          │
// │ View → this ViewModel → MediaUploading (Cloudinary) + AvatarSaving       │
// │ (the profile store, which is saved online).                              │
// │                                                                          │
// │ The view only does:  viewModel.upload(photoData)                         │
// │ and reads `state` to show progress / success / an error message.         │
// └──────────────────────────────────────────────────────────────────────────┘

/// Stores the uploaded image's URL on the member's profile.
@MainActor
protocol AvatarSaving {
    func saveAvatar(url: URL, publicID: String) async throws
}

/// Saves the photo with the rest of the profile (online, AccountCloudSync sends it to the database).
@MainActor
struct ProfileAvatarSaver: AvatarSaving {
    let profile: ProfileStore

    func saveAvatar(url: URL, publicID: String) async throws {
        var updated = profile.profile
        updated.avatarURL = url
        updated.avatarSymbol = nil
        profile.save(updated)
    }
}

@MainActor
@Observable
final class AvatarUploadViewModel {
    enum State: Equatable {
        case idle
        case uploading(progress: Double)
        case succeeded(URL)
        case failed(message: String)
    }

    private(set) var state: State = .idle

    private let uploader: MediaUploading
    private let saver: AvatarSaving
    private var task: Task<Void, Never>?

    init(uploader: MediaUploading, saver: AvatarSaving) {
        self.uploader = uploader
        self.saver = saver
    }

    var isBusy: Bool {
        if case .uploading = state { return true }
        return false
    }

    /// Start an upload. Ignored while another one is running.
    func upload(_ imageData: Data) {
        guard !isBusy else { return }
        state = .uploading(progress: 0)

        task = Task { [weak self] in
            guard let self else { return }
            let media: UploadedMedia
            do {
                media = try await uploader.uploadAvatar(imageData) { [weak self] fraction in
                    Task { @MainActor in self?.updateProgress(fraction) }
                }
            } catch is CancellationError {
                state = .idle
                return
            } catch let error as MediaUploadError {
                state = error == .cancelled ? .idle : .failed(message: error.errorDescription ?? Self.genericError)
                return
            } catch {
                state = .failed(message: Self.genericError)
                return
            }

            do {
                try await saver.saveAvatar(url: media.secureURL, publicID: media.publicID)
                state = .succeeded(media.secureURL)
            } catch {
                state = .failed(message: "Your photo uploaded but couldn't be saved. Please try again.")
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        if isBusy { state = .idle }
    }

    /// The photo picker could not hand over the chosen photo (for example an iCloud photo while offline).
    func couldNotRead() {
        guard !isBusy else { return }
        state = .failed(message: "That photo couldn't be opened. Check your connection or choose another one.")
    }

    /// Call after the view has shown a success / error message.
    func reset() {
        if !isBusy { state = .idle }
    }

    private func updateProgress(_ fraction: Double) {
        guard case .uploading = state else { return }
        state = .uploading(progress: fraction)
    }

    private static let genericError = "Couldn't update your photo. Please try again."
}
