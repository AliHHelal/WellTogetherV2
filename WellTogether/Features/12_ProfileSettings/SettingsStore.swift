import Foundation
import Observation

// ┌──────────────────────────────────────────────────────────────────────────┐
// │ SettingsStore — visibility, notification preferences, units.             │
// │ OWNER: Ali Hussain (Feature 12)                                          │
// │ Use `settings.volumeText(ml)` / `settings.weightText(kg)` to display     │
// │ amounts in the member's chosen units. Store values in ml and kg.         │
// └──────────────────────────────────────────────────────────────────────────┘

/// Who can see the member's profile.
enum ProfileVisibility: String, Codable, CaseIterable, Identifiable, Hashable {
    case everyone = "Everyone"
    case friends = "Friends"
    case onlyMe = "Only me"

    var id: String { rawValue }

    /// Labels used in the design ("Public / Friends / Private").
    var label: String {
        switch self {
        case .everyone: return "Public"
        case .friends: return "Friends"
        case .onlyMe: return "Private"
        }
    }
}

/// Millilitres or ounces.
enum VolumeUnit: String, Codable, CaseIterable, Identifiable, Hashable {
    case ml
    case flOz

    var id: String { rawValue }
    var label: String { self == .ml ? "ml" : "fl oz" }

    private static let mlPerFlOz = 29.5735

    func fromML(_ ml: Double) -> Double { self == .ml ? ml : ml / Self.mlPerFlOz }
    func toML(_ value: Double) -> Double { self == .ml ? value : value * Self.mlPerFlOz }
    var decimals: Int { self == .ml ? 0 : 1 }

    /// Quick-add amounts in this unit.
    var quickAdds: [Double] { self == .ml ? [250, 500] : [8, 16] }
}

/// Kilograms or pounds.
enum WeightUnit: String, Codable, CaseIterable, Identifiable, Hashable {
    case kg
    case lb

    var id: String { rawValue }
    var label: String { rawValue }

    private static let lbPerKg = 2.20462

    func fromKG(_ kg: Double) -> Double { self == .kg ? kg : kg * Self.lbPerKg }
    func toKG(_ value: Double) -> Double { self == .kg ? value : value / Self.lbPerKg }
}

/// Everything the member can change in Settings.
struct AppSettings: Codable, Equatable {
    var visibility: ProfileVisibility = .friends
    var notifyWorkoutReminders = false
    var notifyFeedback = true
    var notifyFriendRequests = true
    var notifyChallenges = true
    var notifyGroups = true
    var notifyBadges = true
    var notifyPosts = true
    var volumeUnit: VolumeUnit = .ml
    var weightUnit: WeightUnit = .kg

    init() {}

    /// Older saved settings don't have newer keys — fall back to the defaults instead of resetting everything.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        visibility = try c.decodeIfPresent(ProfileVisibility.self, forKey: .visibility) ?? d.visibility
        notifyWorkoutReminders = try c.decodeIfPresent(Bool.self, forKey: .notifyWorkoutReminders) ?? d.notifyWorkoutReminders
        notifyFeedback = try c.decodeIfPresent(Bool.self, forKey: .notifyFeedback) ?? d.notifyFeedback
        notifyFriendRequests = try c.decodeIfPresent(Bool.self, forKey: .notifyFriendRequests) ?? d.notifyFriendRequests
        notifyChallenges = try c.decodeIfPresent(Bool.self, forKey: .notifyChallenges) ?? d.notifyChallenges
        notifyGroups = try c.decodeIfPresent(Bool.self, forKey: .notifyGroups) ?? d.notifyGroups
        notifyBadges = try c.decodeIfPresent(Bool.self, forKey: .notifyBadges) ?? d.notifyBadges
        notifyPosts = try c.decodeIfPresent(Bool.self, forKey: .notifyPosts) ?? d.notifyPosts
        volumeUnit = try c.decodeIfPresent(VolumeUnit.self, forKey: .volumeUnit) ?? d.volumeUnit
        weightUnit = try c.decodeIfPresent(WeightUnit.self, forKey: .weightUnit) ?? d.weightUnit
    }
}

/// Keeps the settings and shows amounts in the chosen units.
@Observable
final class SettingsStore {
    private(set) var settings: AppSettings

    private static let key = "settings"

    /// Online: sends the change to the database (AccountCloudSync).
    @ObservationIgnored var onChange: (() -> Void)?

    init() {
        settings = Persistence.load(AppSettings.self, key: Self.key) ?? AppSettings()
    }

    /// Saves the new settings and tells the cloud sync.
    func save(_ updated: AppSettings) {
        settings = updated
        Persistence.save(updated, key: Self.key)
        onChange?()
    }

    /// Shows what the database has. Never sent back.
    func apply(_ remote: AppSettings) { settings = remote }

    // MARK: Notification categories

    /// True when the member wants this kind of notification.
    func isEnabled(_ kind: NotificationKind) -> Bool {
        switch kind {
        case .trainingFeedback: return settings.notifyFeedback
        case .friendRequest: return settings.notifyFriendRequests
        case .challengeUpdate: return settings.notifyChallenges
        case .groupActivity: return settings.notifyGroups
        case .badgeEarned: return settings.notifyBadges
        case .postActivity: return settings.notifyPosts
        case .planUpdate: return settings.notifyFeedback
        case .accountNotice: return true   // safety messages can't be turned off
        }
    }

    // MARK: Unit helpers

    var volumeUnit: VolumeUnit { settings.volumeUnit }
    var weightUnit: WeightUnit { settings.weightUnit }

    /// 1500 -> "1,500 ml"  (or "50.7 fl oz")
    func volumeText(_ ml: Double) -> String {
        let unit = settings.volumeUnit
        return "\(Format.number(unit.fromML(ml), decimals: unit.decimals)) \(unit.label)"
    }

    /// Number only, in the chosen unit (for text fields).
    func volumeValue(_ ml: Double) -> Double {
        let unit = settings.volumeUnit
        let value = unit.fromML(ml)
        return unit == .ml ? value.rounded() : (value * 10).rounded() / 10
    }

    /// 80 -> "80 kg"  (or "176.4 lb")
    func weightText(_ kg: Double) -> String {
        let unit = settings.weightUnit
        return "\(Format.number(unit.fromKG(kg), decimals: 1)) \(unit.label)"
    }
}
