import SwiftUI

/// Shapes and sizes of the Gaming theme's shared controls: buttons, cards and
/// chips. Edit the numbers here to restyle every screen at once. Colours stay
/// in `GamingPalette` and `GameColors`.
///
/// Classic never reads these values.
enum GamingStyle {
    // MARK: Primary button (the accent call to action)
    static let primaryButtonCornerRadius: CGFloat = 14
    static let primaryButtonVerticalPadding: CGFloat = 15
    static let primaryButtonFontSize: CGFloat = 16
    static let primaryButtonFontWeight: Font.Weight = .semibold
    /// Height of a solid edge under the button, flattened when pressed. 0 turns it off.
    static let primaryButtonDepth: CGFloat = 0
    /// How dark the edge is compared with the button: 0 is black, 1 is the button colour.
    static let primaryButtonEdgeBrightness: Double = 0.65

    // MARK: Secondary button
    static let secondaryButtonCornerRadius: CGFloat = 14
    static let secondaryButtonBorderWidth: CGFloat = 1
    static let secondaryButtonFontWeight: Font.Weight = .medium

    // MARK: Cards
    static let cardCornerRadius: CGFloat = 16
    static let heroCardCornerRadius: CGFloat = 18
    static let cardBorderWidth: CGFloat = 1

    // MARK: Type
    /// Design of everyday Gaming text. `.default` is SF Pro.
    static let textDesign: Font.Design = .default
    /// Design of headings and hero numbers. `.serif` is New York.
    static let headingDesign: Font.Design = .serif
    /// Weight used for emphasised figures such as XP and level numbers.
    static let emphasisWeight: Font.Weight = .semibold

    // MARK: Choice chips
    /// Chips are pill-shaped in Gaming.
    static let chipFontWeight: Font.Weight = .medium
}

extension GamingPalette {
    /// The darker edge under the primary button, derived from the accent so
    /// every preset gets a matching edge.
    var accentEdge: Color {
        let value = hex(.accent)
        let factor = GamingStyle.primaryButtonEdgeBrightness
        return Color(
            .sRGB,
            red: Double((value >> 16) & 255) / 255 * factor,
            green: Double((value >> 8) & 255) / 255 * factor,
            blue: Double(value & 255) / 255 * factor,
            opacity: 1
        )
    }
}
