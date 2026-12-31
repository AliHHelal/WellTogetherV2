import SwiftUI

// Display helpers for goals. Water is stored in ml (shown in the member's unit), sleep in hours,
// everything else in the goal's own unit.

/// Numbers that are put INTO a text field. `Format.number` adds a thousands separator ("1,500"), which
/// `Format.parse` reads back as a decimal point (1.5), so a form must never be filled with it.
enum FieldText {
    /// The number as plain text for an input field, without a thousands separator.
    static func number(_ value: Double, decimals: Int = 0) -> String {
        let scale = [1.0, 10.0, 100.0][min(max(decimals, 0), 2)]
        let rounded = (value * scale).rounded() / scale
        return rounded == rounded.rounded() ? String(Int(rounded)) : String(rounded)
    }
}

/// The goal's numbers as text in the member's own units.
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
