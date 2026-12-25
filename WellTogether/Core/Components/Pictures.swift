import SwiftUI

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ Pictures from the internet (Cloudinary photos, exercise pictures).       │
// │ SHARED (Sprint 5, Ali). A picture that is missing, still loading or      │
// │ can't be loaded never leaves a hole: the symbol is shown instead.        │
// └──────────────────────────────────────────────────────────────────────────┘

/// Small square picture for a list row. Same size and corners as `IconTile`.
struct PictureTile: View {
    let url: URL?
    var systemName: String = "photo"
    var tint: Color = WTColor.orange
    var size: CGFloat = 52

    var body: some View {
        if let url {
            AsyncImage(url: url) { phase in
                if let image = phase.image {
                    image.resizable().scaledToFill()
                } else {
                    IconTile(systemName: systemName, tint: tint, size: size)
                }
            }
            .frame(width: size, height: size)
            .background(Color.white)   // drawings have a transparent background
            .clipShape(RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
            .accessibilityHidden(true)
        } else {
            IconTile(systemName: systemName, tint: tint, size: size)
        }
    }
}

/// Full-width picture with a fixed height, for detail screens and posts.
struct PictureBanner: View {
    let url: URL
    var height: CGFloat = 220
    /// Drawings and exercise photos must not lose their edges; photos in posts may.
    var showsWholePicture = false
    let accessibilityLabel: String

    var body: some View {
        AsyncImage(url: url) { phase in
            if let image = phase.image {
                if showsWholePicture {
                    image.resizable().scaledToFit()
                } else {
                    image.resizable().scaledToFill()
                }
            } else if phase.error != nil {
                Label("This picture couldn't be loaded", systemImage: "photo")
                    .font(.footnote)
                    .foregroundStyle(WTColor.textSecondary)
            } else {
                ProgressView()
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(showsWholePicture ? Color.white : WTColor.surface2)
        .clipShape(RoundedRectangle(cornerRadius: WTRadius.control, style: .continuous))
        .contentShape(Rectangle())
        .accessibilityElement()
        .accessibilityLabel(accessibilityLabel)
        .accessibilityAddTraits(.isImage)
    }
}
