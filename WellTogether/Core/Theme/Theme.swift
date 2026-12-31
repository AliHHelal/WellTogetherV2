import SwiftUI
import UIKit

// MARK: - Colour helpers

/// Makes a UIKit colour from a hex number.
extension UIColor {
    /// Splits the hex number into its red, green and blue parts.
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

/// Makes SwiftUI colours, including one that changes between light and dark mode.
extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(UIColor(hex: hex, alpha: CGFloat(alpha)))
    }

    /// A colour that adapts to light / dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

// MARK: - Palette (WellTogether brand palette — dark-first)
//
// RULES (from the team's Figma design system):
//  • Hot orange is the ONLY filled action colour. One primary button per screen,
//    with charcoal text on it.
//  • Volt lime is for progress, streaks and achievements. NEVER for buttons.
//  • Blue = wellness, Violet = coach / advisor / AI.

/// Every colour the app uses. Screens never write a colour themselves.
enum WTColor {
    static let background    = Color(light: 0xF2F3F5, dark: 0x15171C)   // Charcoal
    static let surface1      = Color(light: 0xFFFFFF, dark: 0x1E2128)
    static let surface2      = Color(light: 0xE8EAED, dark: 0x272B34)
    static let border        = Color(light: 0xD3D7DD, dark: 0x343944)
    static let textPrimary   = Color(light: 0x15171C, dark: 0xF5F6F8)
    static let textSecondary = Color(light: 0x5B6470, dark: 0x9AA3AF)   // Cool gray
    static let textMuted     = Color(hex: 0x7C8491)                     // Muted

    static let orange        = Color(hex: 0xFF5A1F)                     // Hot orange (fills)
    static let orangeText    = Color(light: 0xC23A08, dark: 0xFF5A1F)   // orange used as text
    static let lime          = Color(hex: 0xC6F135)                     // Volt lime (progress)
    static let limeText      = Color(light: 0x4F6B00, dark: 0xC6F135)
    static let blue          = Color(hex: 0x4DA3FF)                     // Wellness
    static let violet        = Color(hex: 0xA78BFA)                     // Coach / advisor / AI
    static let success       = Color(hex: 0x2FD27F)
    static let warning       = Color(hex: 0xFFB020)
    static let error         = Color(hex: 0xFF4D6D)

    /// Text colour to use ON an orange fill.
    static let onAccent      = Color(hex: 0x15171C)
}

// MARK: - Spacing & radii

/// The standard gaps between items.
enum WTSpace {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 20
    static let xl: CGFloat = 32
}

/// The standard corner sizes.
enum WTRadius {
    static let card: CGFloat = 22
    static let control: CGFloat = 16
    static let chip: CGFloat = 12
}

// MARK: - Typography
//
// The Figma file uses a bold condensed face for titles. We use the system font with
// the condensed width so no font files are needed. To use Barlow Condensed instead,
// add the font files and swap `.font(...)` in `wtTitle()`.

/// The text styles used on every screen.
extension View {
    /// Big uppercase screen title.
    func wtTitle() -> some View {
        self.font(.system(.largeTitle, weight: .black))
            .fontWidth(.condensed)
            .textCase(.uppercase)
            .foregroundStyle(WTColor.textPrimary)
    }

    /// Smaller condensed heading used inside cards.
    func wtHeading() -> some View {
        self.font(.system(.title3, weight: .heavy))
            .fontWidth(.condensed)
            .foregroundStyle(WTColor.textPrimary)
    }

    /// Small grey uppercase label above a group ("TODAY AT A GLANCE").
    func wtSectionLabel() -> some View {
        self.font(.caption.weight(.semibold))
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(WTColor.textSecondary)
    }

    func wtSecondaryText() -> some View {
        self.font(.subheadline).foregroundStyle(WTColor.textSecondary)
    }
}

// MARK: - Background

/// The background behind every screen.
struct WTBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            WTColor.background
            if scheme == .dark {
                RadialGradient(colors: [WTColor.orange.opacity(0.30), Color.clear],
                               center: .topTrailing, startRadius: 0, endRadius: 440)
                RadialGradient(colors: [WTColor.blue.opacity(0.20), Color.clear],
                               center: .leading, startRadius: 0, endRadius: 380)
                RadialGradient(colors: [WTColor.violet.opacity(0.14), Color.clear],
                               center: .bottomTrailing, startRadius: 0, endRadius: 360)
            }
        }
        .ignoresSafeArea()
    }
}
