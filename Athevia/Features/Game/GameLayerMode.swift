import Foundation

/// How much of the game layer the athlete sees. Presentation only: the plan,
/// prescriptions and training decisions are the same in every mode.
enum GameLayerMode: String, CaseIterable, Identifiable, Sendable {
    /// Levels, XP, streaks, stars and milestones.
    case full
    /// Progress, streaks, stars and milestones, without XP figures.
    case subtle
    /// No game elements anywhere.
    case off

    static let preferenceKey = "athevia.gameLayerMode.v1"
    static let `default` = GameLayerMode.full

    var id: String { rawValue }

    static func resolve(_ rawValue: String?) -> Self {
        rawValue.flatMap(Self.init(rawValue:)) ?? .default
    }

    var showsGame: Bool { self != .off }
    var showsXP: Bool { self == .full }

    var displayName: String {
        switch self {
        case .full: "Full"
        case .subtle: "Subtle"
        case .off: "Off"
        }
    }

    var summary: String {
        switch self {
        case .full: "Levels, XP, streaks, stars and milestones."
        case .subtle: "Streaks, stars and milestones without XP."
        case .off: "No game elements. Your training is unchanged."
        }
    }
}
