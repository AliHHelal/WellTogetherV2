import Foundation

/// One place for switches the team flips while building.
enum AppConfig {

    /// true skips sign-in and opens the app as `debugRole`, which is handy while you work on one screen.
    /// Keep it `false` in main: members sign in once and stay signed in (Sprint 4).
    static let bypassAuth = false

    /// Which role the app starts as when `bypassAuth` is true.
    /// Change to `.fitnessCoach`, `.advisor` or `.admin` to work on those flows.
    /// (You can also switch role at runtime: Profile → Settings → Developer tools.)
    static let debugRole: UserRole = .member

    /// The brand is dark-first, but the assessment requires light AND dark mode, so the app follows the
    /// system setting by default. Set to true to force dark while you work on a screen.
    static let forceDarkMode = false

    /// Shows "Developer tools" (switch role, jump to any screen, reset demo data) in Settings, and the buttons that
    /// stand in for another person. Never visible online: real accounts have real roles and real friends.
    static var showDeveloperTools: Bool { Persistence.usesDemoData }

    // MARK: AI Wellness Assistant (Feature 9 · Ali)

    /// The Cloudflare Worker in backend/ai-proxy. Not a secret (the OpenRouter key stays on the Worker).
    /// Set to `nil` to use only the built-in mock replies.
    static let aiProxyURL: URL? = URL(string: "https://welltogether-ai.welltogether-group04.workers.dev")

    /// Only needed if you also set the optional CLIENT_TOKEN secret on the Worker.
    /// It ships inside the app, so it is NOT a secret and not real authentication.
    static let aiClientToken: String? = nil
}
