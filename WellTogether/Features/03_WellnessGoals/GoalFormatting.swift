import SwiftUI

// Display helpers for goals. Water is stored in ml (shown in the member's unit), sleep in hours,
// everything else in the goal's own unit.

extension WellnessGoal {
    /// "1,500 ml" · "7.5 hours" · "20 minutes"
    func valueText(_ value: Double, settings: SettingsStore) -> String {
        switch category {
        case .water: return settings.volumeText(value)
        case .sleep: return "\(Format.number(value, decimals: 1)) hours"
        default: return "\(Format.number(value, decimals: 1)) \(unit)"
        }
    }

    func targetText(settings: SettingsStore) -> String {
        valueText(dailyTarget, settings: settings)
    }

    /// "1,500 / 2,000 ml" · "8 / 8 hours"
    func progressText(value: Double, settings: SettingsStore) -> String {
        switch category {
        case .water:
            let unit = settings.volumeUnit
            let current = Format.number(settings.volumeValue(value), decimals: unit.decimals)
            let target = Format.number(settings.volumeValue(dailyTarget), decimals: unit.decimals)
            return "\(current) / \(target) \(unit.label)"
        case .sleep:
            return "\(Format.number(value, decimals: 1)) / \(Format.number(dailyTarget, decimals: 1)) hours"
        default:
            return "\(Format.number(value, decimals: 1)) / \(Format.number(dailyTarget, decimals: 1)) \(unit)"
        }
    }
}
