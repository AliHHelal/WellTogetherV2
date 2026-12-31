import SwiftUI
import PhotosUI

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ PhotoField — "Add photo" for a form (posts, groups).                     │
// │ SHARED (Sprint 5, Ali). The same upload as the profile photo: checked,   │
// │ shrunk, location data removed, sent to Cloudinary. The form only keeps   │
// │ the address of the uploaded picture.                                     │
// │                                                                          │
// │     PhotoField(url: $vm.photoURL, isUploading: $vm.isUploadingPhoto)     │
// └──────────────────────────────────────────────────────────────────────────┘

/// Lets the user add or change the photo of a post or a group.
struct PhotoField: View {
    @Binding var url: URL?
    /// Lets the form disable its Save button while a photo is on its way.
    @Binding var isUploading: Bool
    var title = "Add photo (optional)"

    @State private var pickerItem: PhotosPickerItem?
    @State private var upload: AvatarUploadViewModel?

    var body: some View {
        let state = upload?.state ?? .idle
        let hasPhoto = url != nil
        VStack(alignment: .leading, spacing: 10) {
            if let url {
                PictureBanner(url: url, accessibilityLabel: "Attached photo")
            }

            if case .uploading(let progress) = state {
                WTProgressBar(value: progress, tint: WTColor.orange)
                HStack {
                    Text("Uploading \(Format.percent(progress))").wtSecondaryText()
                    Spacer()
                    Button("Cancel") { upload?.cancel() }
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(WTColor.orangeText)
                        .frame(minHeight: 44)
                }
            } else {
                PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                    Label(hasPhoto ? "Change photo" : title, systemImage: "photo.badge.plus")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(WTColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .wtGlass(radius: WTRadius.control)
                }
                .buttonStyle(.plain)
                if hasPhoto {
                    LinkButton(title: "Remove photo", systemImage: "xmark.circle") { url = nil }
                }
            }

            if case .failed(let message) = state {
                InlineMessage(text: message, kind: .error)
            }
        }
        .onAppear {
            if upload == nil {
                upload = AvatarUploadViewModel(uploader: MediaUploadService(), saver: FormPhotoSaver { url = $0 })
            }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            pickerItem = nil
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    upload?.upload(data)
                } else {
                    upload?.couldNotRead()
                }
            }
        }
        .onChange(of: upload?.isBusy) { _, busy in isUploading = busy == true }
        .onDisappear { upload?.cancel() }
    }
}

/// Gives the uploaded photo's address back to the form.
@MainActor
private struct FormPhotoSaver: AvatarSaving {
    let save: (URL) -> Void
    func saveAvatar(url: URL, publicID: String) async throws { save(url) }
}
