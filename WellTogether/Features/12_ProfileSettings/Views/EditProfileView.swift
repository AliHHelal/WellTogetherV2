import SwiftUI
import PhotosUI

// Edit Profile — Feature 12 · OWNER: Ali Hussain
// Design: Figma "Edit Profile" (24:4027) · design document page 75.
//
// Editable profile information with a single save path and a clear cancel action.
// Nothing is committed until Save Changes (a photo upload is saved when it finishes, see AvatarEditorSheet).
//
// DEVIATION FROM THE DESIGN DOCUMENT: the document says "no file is uploaded". The group chose to add real
// photo upload (Cloudinary free plan, unsigned preset). The avatar symbols from the document are still there.

/// The screen for changing the profile.
struct EditProfileView: View {
    @Environment(ProfileStore.self) private var profileStore
    @Environment(Router.self) private var router
    @State private var viewModel: EditProfileViewModel?
    @State private var showAvatarEditor = false
    @State private var showDiscard = false

    var body: some View {
        Group {
            if let viewModel {
                form(viewModel)
            } else {
                WTBackground()
            }
        }
        .task {
            if viewModel == nil { viewModel = EditProfileViewModel(profile: profileStore.profile) }
        }
        .wtBackPill("My Profile")
    }

    /// The fields of the form.
    @ViewBuilder
    private func form(_ vm: EditProfileViewModel) -> some View {
        @Bindable var vm = vm

        WTScreen(title: "Edit Profile") {
            VStack(alignment: .leading, spacing: WTSpace.m) {
                Button { showAvatarEditor = true } label: {
                    VStack(spacing: 8) {
                        AvatarView(name: vm.draft.displayName, symbol: vm.draft.avatarSymbol,
                                   imageURL: vm.draft.avatarURL, size: 88)
                        Text("Change photo or avatar")
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.orangeText)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Change photo or avatar")

                WTTextField(title: "Display name", text: $vm.draft.displayName, prompt: "Your name",
                            error: vm.nameError)
                WTTextField(title: "Username", text: $vm.draft.username, prompt: "alex_m",
                            capitalization: .never, error: vm.usernameError)
                WTTextArea(title: "Bio", text: $vm.draft.bio, prompt: "Tell people about your goals", lines: 2...5)

                FormRow(title: "Main goal") {
                    Picker("Main goal", selection: $vm.draft.fitnessGoal) {
                        ForEach(FitnessGoal.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(WTColor.orangeText)
                }
                FormRow(title: "Experience level") {
                    Picker("Experience level", selection: $vm.draft.experience) {
                        ForEach(ExperienceLevel.allCases) { Text($0.title).tag($0) }
                    }
                    .labelsHidden().tint(WTColor.orangeText)
                }
                FormRow(title: "Weekly workouts") {
                    Stepper("\(vm.draft.weeklyTarget) a week", value: $vm.draft.weeklyTarget, in: 1...14)
                        .fixedSize()
                        .foregroundStyle(WTColor.textPrimary)
                }
            }
        }
        .safeAreaInset(edge: .bottom) {
            WTBottomBar {
                PrimaryButton(title: "Save Changes") {
                    if vm.save(into: profileStore) { router.pop() }
                }
                LinkButton(title: "Cancel") {
                    if vm.hasChanges { showDiscard = true } else { router.pop() }
                }
            }
        }
        .confirmationDialog("Discard your changes?", isPresented: $showDiscard, titleVisibility: .visible) {
            Button("Discard Changes", role: .destructive) { router.pop() }
            Button("Keep Editing", role: .cancel) {}
        }
        .sheet(isPresented: $showAvatarEditor) {
            AvatarEditorSheet(
                name: vm.draft.displayName,
                currentSymbol: vm.draft.avatarSymbol,
                currentURL: vm.draft.avatarURL,
                onSymbol: { vm.chooseSymbol($0) },
                onUploaded: { vm.applyUploadedAvatar($0) })
        }
    }
}

// MARK: - Avatar editor (photo upload + symbols)

/// Bottom sheet opened from Edit Profile.
///   • "Choose photo"  → PhotosPicker → AvatarUploadViewModel → Cloudinary (unsigned preset) → URL saved to the profile
///   • symbol grid     → the avatar placeholders from the design document
private struct AvatarEditorSheet: View {
    let name: String
    let currentSymbol: String?
    let currentURL: URL?
    let onSymbol: (String?) -> Void
    let onUploaded: (URL) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(ProfileStore.self) private var profileStore
    @State private var pickerItem: PhotosPickerItem?
    @State private var upload: AvatarUploadViewModel?
    @State private var previewURL: URL?
    @State private var previewSymbol: String?

    var body: some View {
        NavigationStack {
            ZStack {
                WTBackground()
                ScrollView {
                    VStack(alignment: .leading, spacing: WTSpace.l) {
                        AvatarView(name: name, symbol: previewSymbol, imageURL: previewURL, size: 96)
                            .frame(maxWidth: .infinity)

                        photoSection

                        VStack(alignment: .leading, spacing: 10) {
                            SectionLabel("Or pick an avatar")
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 12)], spacing: 12) {
                                symbolButton(nil)
                                ForEach(ProfileStore.avatarSymbols, id: \.self) { symbolButton($0) }
                            }
                        }
                    }
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    .padding(WTSpace.l)
                }
            }
            .navigationTitle("Profile photo")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.large])
        .tint(WTColor.orange)
        .task {
            previewURL = currentURL
            previewSymbol = currentSymbol
            if upload == nil { upload = makeUploadModel() }
        }
        .onChange(of: pickerItem) { _, item in
            guard let item else { return }
            Task { await handle(item) }
        }
        .onChange(of: upload?.state) { _, state in
            if case .succeeded(let url) = state {
                previewURL = url
                previewSymbol = nil
                onUploaded(url)
            }
        }
        .onDisappear { upload?.cancel() }
    }

    // MARK: Photo

    /// Choosing a photo, with the progress of the upload.
    @ViewBuilder
    private var photoSection: some View {
        let state = upload?.state ?? .idle
        // Read the main-actor view model here, not inside the PhotosPicker label closure
        // (that closure is nonisolated in the Xcode 16 SDK and produced a Swift 6 warning).
        let isBusy = upload?.isBusy == true
        VStack(alignment: .leading, spacing: 10) {
            PhotosPicker(selection: $pickerItem, matching: .images, photoLibrary: .shared()) {
                HStack(spacing: 8) {
                    Image(systemName: "photo.on.rectangle")
                    Text(isBusy ? "Uploading…" : "Choose photo").fontWeight(.semibold)
                }
                .font(.body)
                .foregroundStyle(WTColor.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .wtGlass(radius: WTRadius.control)
            }
            .disabled(isBusy)

            switch state {
            case .idle:
                Text("JPG, PNG, HEIC or WebP. We shrink and re-save it as a small JPEG; location data is removed.")
                    .font(.footnote).foregroundStyle(WTColor.textSecondary)
            case .uploading(let progress):
                VStack(alignment: .leading, spacing: 6) {
                    WTProgressBar(value: progress, tint: WTColor.orange)
                    HStack {
                        Text("Uploading \(Format.percent(progress))").wtSecondaryText()
                        Spacer()
                        Button("Cancel") { upload?.cancel(); pickerItem = nil }
                            .font(.footnote.weight(.semibold)).foregroundStyle(WTColor.orangeText)
                    }
                }
            case .succeeded:
                InlineMessage(text: "Photo updated. Tap Save Changes on the previous screen to keep your other edits.",
                              kind: .success)
            case .failed(let message):
                InlineMessage(text: message, kind: .error)
            }
        }
    }

    /// One symbol to use in place of a photo.
    private func symbolButton(_ symbol: String?) -> some View {
        let selected = previewURL == nil && previewSymbol == symbol
        return Button {
            previewSymbol = symbol
            previewURL = nil
            onSymbol(symbol)
        } label: {
            ZStack {
                Circle().fill(selected ? WTColor.orange.opacity(0.16) : WTColor.surface2.opacity(0.7))
                Circle().strokeBorder(selected ? WTColor.orange : WTColor.border, lineWidth: selected ? 2 : 1)
                if let symbol {
                    Image(systemName: symbol).font(.title3).foregroundStyle(selected ? WTColor.orangeText : WTColor.textPrimary)
                } else {
                    Text(AvatarView(name: name).initialsText).font(.headline).foregroundStyle(WTColor.textPrimary)
                }
            }
            .frame(width: 64, height: 64)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(symbol == nil ? "Use my initials" : "Avatar \(symbol ?? "")")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    // MARK: Wiring

    /// The photo goes to Cloudinary; its address is saved with the profile.
    private func makeUploadModel() -> AvatarUploadViewModel {
        AvatarUploadViewModel(uploader: MediaUploadService(), saver: ProfileAvatarSaver(profile: profileStore))
    }

    /// Reads the chosen photo and starts the upload.
    private func handle(_ item: PhotosPickerItem) async {
        defer { pickerItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            upload?.couldNotRead()
            return
        }
        upload?.upload(data)
    }
}
