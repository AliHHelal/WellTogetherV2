import Foundation

/// Cloudinary settings read from `Config/Cloudinary.plist` (git-ignored; copy from `config-examples/`).
///
/// Only two PUBLIC values live here: the cloud name and the name of an **unsigned** upload preset.
/// The Cloudinary API secret is never needed by this app and must never be added to it —
/// everything the upload is allowed to do (formats, size, folder, transformation) is enforced
/// by the preset in the Cloudinary console. See docs/ARCHITECTURE.md.
struct CloudinaryConfig: Equatable, Sendable {
    let cloudName: String
    let uploadPreset: String

    /// `POST` multipart target for unsigned image uploads.
    var uploadURL: URL { URL(string: "https://api.cloudinary.com/v1_1/\(cloudName)/image/upload")! }

    /// Every URL Cloudinary returns for this account starts with this. Anything else is rejected.
    var deliveryPrefix: String { "https://res.cloudinary.com/\(cloudName)/" }

    /// Returns nil when the file is missing or still has the template placeholders,
    /// so the app keeps working (uploads simply report "not configured").
    static func load(bundle: Bundle = .main) -> CloudinaryConfig? {
        guard let url = bundle.url(forResource: "Cloudinary", withExtension: "plist"),
              let data = try? Data(contentsOf: url),
              let raw = try? PropertyListSerialization.propertyList(from: data, format: nil),
              let dict = raw as? [String: Any],
              let cloud = (dict["CloudName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              let preset = (dict["UploadPreset"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
              isValid(cloud), !preset.isEmpty, preset != "REPLACE_ME"
        else { return nil }
        return CloudinaryConfig(cloudName: cloud, uploadPreset: preset)
    }

    /// Cloud names are letters, digits, `-` and `_`. This also keeps `uploadURL` safe to build.
    private static func isValid(_ cloud: String) -> Bool {
        !cloud.isEmpty && cloud != "REPLACE_ME"
            && cloud.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil
    }
}
