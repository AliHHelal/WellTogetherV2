import Foundation

/// One place for switches the team flips while building.
enum AppConfig {

    /// While teammates are still building the Authentication screens (Feature 1),
    /// this skips straight into the app as `debugRole` so everybody can work on their own screens.
    ///
    /// ➜ SAYED: set this to `false` once Welcome / Login / Sign Up work.
    static let bypassAuth = true

    /// Which role the app starts as when `bypassAuth` is true.
    /// Change to `.fitnessCoach`, `.advisor` or `.admin` to work on those flows.
    /// (You can also switch role at runtime: Profile → Settings → Developer tools.)
    static let debugRole: UserRole = .member

    /// The brand is dark-first, but the assessment requires light AND dark mode, so the app follows the
    /// system setting by default. Set to true to force dark while you work on a screen.
    static let forceDarkMode = false

    /// Shows "Developer tools" (switch role, jump to any screen, reset demo data) in Settings.
    /// Set to false for the final demo if you don't want it visible.
    static let showDeveloperTools = true

    // MARK: AI Wellness Assistant (Feature 9 · Ali)

    /// The Cloudflare Worker in backend/ai-proxy, e.g. URL(string: "https://welltogether-ai.<subdomain>.workers.dev").
    /// Not a secret. Leave `nil` until the Worker is deployed; the assistant then uses the built-in mock replies.
    static let aiProxyURL: URL? = nil

    /// Only needed if you also set the optional CLIENT_TOKEN secret on the Worker.
    /// It ships inside the app, so it is NOT a secret and not real authentication.
    static let aiClientToken: String? = nil
}
