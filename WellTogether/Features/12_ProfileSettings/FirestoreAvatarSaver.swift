import Foundation
import FirebaseAuth
import FirebaseFirestore

/// Saves the Cloudinary `secure_url` + `public_id` on the signed-in member's public profile:
///
///     publicProfiles/{uid}.avatar = { url, publicId }
///
/// The Firestore rules only accept URLs from our own Cloudinary cloud (see firestore.rules).
@MainActor
struct FirestoreAvatarSaver: AvatarSaving {
    enum SaveError: Error { case notSignedIn }

    func saveAvatar(url: URL, publicID: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw SaveError.notSignedIn }
        // updateData (not setData) so a missing profile fails loudly instead of creating a half-empty one.
        try await Firestore.firestore().collection("publicProfiles").document(uid).updateData([
            "avatar": ["url": url.absoluteString, "publicId": publicID],
            "updatedAt": FieldValue.serverTimestamp(),
        ])
    }
}
