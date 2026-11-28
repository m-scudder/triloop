import SwiftUI
#if os(iOS)
import UIKit
#endif

/// Colours used only by the game layer (XP, levels, streaks, stars, shields,
/// milestones, the steady streak).
///
/// This is the single place to recolour the game layer. Each role has one
/// Classic value and one Gaming mapping:
/// - Classic values are fixed hex colours, so they can be tried out by editing
///   one number below.
/// - Gaming values map onto `GamingPalette` roles, so every Gaming preset
///   (Neon Arcade, Ocean Quest, …) recolours the game layer automatically. To
///   make a role ignore the preset, return a fixed hex instead.
///
/// Presentation only. Never use these values when making training decisions.
enum GameColorRole: CaseIterable, Hashable, Sendable {
    /// XP figures and the level bar fill.
    case xp
    /// Background of the level tile ("7").
    case levelTile
    /// Text on the level tile.
    case onLevelTile
    /// Weekly streak flame.
    case streak
    /// Earned star.
    case star
    /// Unearned star.
    case starEmpty
    /// Streak shield.
    case shield
    /// Milestone and badge highlights.
    case milestone
    /// Steady-streak progress during a workout.
    case steady
    /// A rest day that was kept.
    case restKept
}

enum GameColors {
    /// Classic appearance. Edit a hex value to try a different colour.
    static func classicHex(_ role: GameColorRole) -> UInt32 {
        switch role {
        case .xp: 0x1A1C1F
        case .levelTile: 0x1A1C1F
        case .onLevelTile: 0xFFFFFF
        case .streak: 0xFF9500
        case .star: 0xFFB800
        case .starEmpty: 0xD1D1D6
        case .shield: 0x007AFF
        case .milestone: 0xFF9500
        case .steady: 0x34C759
        case .restKept: 0x8C8F9E
        }
    }

    /// Classic colours that must invert in dark mode. Anything not listed here
    /// uses `classicHex` in both light and dark.
    static func classicDarkHex(_ role: GameColorRole) -> UInt32? {
        switch role {
        case .xp, .levelTile: 0xF0F0F0
        case .onLevelTile: 0x121212
        case .starEmpty: 0x48484A
        default: nil
        }
    }

    /// Gaming appearance: which palette role each game colour follows.
    static func gamingRole(_ role: GameColorRole) -> GamingPalette.Role {
        switch role {
        case .xp: .accent
        case .levelTile: .accent
        case .onLevelTile: .onAccent
        case .streak: .running
        case .star: .achievement
        case .starEmpty: .raisedSurface
        case .shield: .highlight
        case .milestone: .achievement
        case .steady: .success
        case .restKept: .rest
        }
    }

    static func color(hex value: UInt32) -> Color {
        Color(
            .sRGB,
            red: Double((value >> 16) & 255) / 255,
            green: Double((value >> 8) & 255) / 255,
            blue: Double(value & 255) / 255,
            opacity: 1
        )
    }

    #if os(iOS)
    static func classicColor(_ role: GameColorRole) -> Color {
        let light = classicHex(role)
        guard let dark = classicDarkHex(role) else { return color(hex: light) }
        return Color(uiColor: UIColor { traits in
            UIColor(color(hex: traits.userInterfaceStyle == .dark ? dark : light))
        })
    }
    #else
    static func classicColor(_ role: GameColorRole) -> Color {
        color(hex: classicHex(role))
    }
    #endif
}

extension AtheviaTheme {
    /// Resolves a game-layer colour for the current appearance.
    func game(_ role: GameColorRole) -> Color {
        isGaming ? palette.color(GameColors.gamingRole(role)) : GameColors.classicColor(role)
    }
}
