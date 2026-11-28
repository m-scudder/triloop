import SwiftUI

/// Shapes and sizes of the Gaming theme's shared controls: buttons, cards and
/// chips. Edit the numbers here to restyle every screen at once. Colours stay
/// in `GamingPalette` and `GameColors`.
///
/// Classic never reads these values.
enum GamingStyle {
    // MARK: Primary button (the lime call to action)
    static let primaryButtonCornerRadius: CGFloat = 18
    static let primaryButtonVerticalPadding: CGFloat = 16
    static let primaryButtonFontSize: CGFloat = 17
    static let primaryButtonFontWeight: Font.Weight = .black
    /// Height of the solid "3D" edge under the button. It flattens when pressed.
    static let primaryButtonDepth: CGFloat = 4
    /// How dark the edge is compared with the button: 0 is black, 1 is the button colour.
    static let primaryButtonEdgeBrightness: Double = 0.65

    // MARK: Secondary button
    static let secondaryButtonCornerRadius: CGFloat = 18
    static let secondaryButtonBorderWidth: CGFloat = 1.5
    static let secondaryButtonFontWeight: Font.Weight = .heavy

    // MARK: Cards
    static let cardCornerRadius: CGFloat = 20
    static let heroCardCornerRadius: CGFloat = 22
    static let cardBorderWidth: CGFloat = 1.5

    // MARK: Choice chips
    /// Chips are pill-shaped in Gaming.
    static let chipFontWeight: Font.Weight = .heavy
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
