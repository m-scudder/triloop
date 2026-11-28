import SwiftUI

enum GameTrophyCategory: String, CaseIterable, Identifiable {
    case all, run, swim, bike, multisport, habits

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .all: "All"
        case .run: "Run"
        case .swim: "Swim"
        case .bike: "Bike"
        case .multisport: "Multi"
        case .habits: "Habits"
        }
    }
}

extension JourneyMilestoneKind {
    /// Every milestone shown in the trophy room, in ladder order.
    /// `.consistency` is a legacy duplicate of `.threeConsistentWeeks`.
    static let trophyOrder: [JourneyMilestoneKind] = [
        .firstRun, .firstContinuousRun, .run10MinutesContinuous, .run20MinutesContinuous,
        .run30MinutesContinuous, .firstFiveK, .first10K, .firstHalfMarathon, .longestRun,
        .firstSwim, .firstPoolLength, .swim100Continuous, .swim250Continuous, .swim500Continuous,
        .swim1KContinuous, .firstOpenWaterSwim, .longestContinuousSwim, .longestTotalSwimWorkout,
        .firstRide, .ride30Minutes, .ride60Minutes, .first20KRide, .first50KRide, .first100KRide,
        .longestRide,
        .firstBrick, .firstTransitionPractice, .firstMultisportWorkout, .firstSuperSprint,
        .firstSprint, .firstOlympic, .first703,
        .firstCompleteTrainingWeek, .threeConsistentWeeks, .tenCompletedPlannedSessions,
        .eventWeek, .eventCompleted
    ]

    var trophyCategory: GameTrophyCategory {
        switch self {
        case .firstRun, .firstContinuousRun, .run10MinutesContinuous, .run20MinutesContinuous,
             .run30MinutesContinuous, .firstFiveK, .first10K, .firstHalfMarathon, .longestRun:
            .run
        case .firstSwim, .firstPoolLength, .swim100Continuous, .swim250Continuous, .swim500Continuous,
             .swim1KContinuous, .firstOpenWaterSwim, .longestContinuousSwim, .longestTotalSwimWorkout:
            .swim
        case .firstRide, .ride30Minutes, .ride60Minutes, .first20KRide, .first50KRide, .first100KRide,
             .longestRide:
            .bike
        case .firstBrick, .firstTransitionPractice, .firstMultisportWorkout, .firstSuperSprint,
             .firstSprint, .firstOlympic, .first703:
            .multisport
        case .firstCompleteTrainingWeek, .threeConsistentWeeks, .tenCompletedPlannedSessions,
             .consistency, .eventWeek, .eventCompleted:
            .habits
        }
    }

    var trophyDiscipline: Discipline? {
        switch trophyCategory {
        case .run: .running
        case .swim: .swimming
        case .bike: .cycling
        case .multisport: .multisport
        case .habits, .all: nil
        }
    }

    var trophySymbol: String {
        switch self {
        case .eventWeek, .eventCompleted, .firstSuperSprint, .firstSprint, .firstOlympic, .first703:
            "flag.checkered"
        case .firstCompleteTrainingWeek, .threeConsistentWeeks, .consistency:
            "flame.fill"
        case .tenCompletedPlannedSessions:
            "checkmark.seal.fill"
        default:
            trophyDiscipline?.symbolName ?? "star.fill"
        }
    }
}

/// Every milestone as a badge: earned ones in colour, the rest locked.
/// The closest unearned distance milestone sits on top with what it takes.
struct GameTrophyRoomView: View {
    @Environment(\.atheviaTheme) private var theme
    let milestones: [JourneyMilestone]
    let next: GameMilestoneProgress?

    @State private var category: GameTrophyCategory = .all

    private var earned: Set<JourneyMilestoneKind> {
        var kinds = Set(milestones.map(\.kind))
        if kinds.contains(.consistency) { kinds.insert(.threeConsistentWeeks) }
        return kinds
    }

    private var latest: JourneyMilestoneKind? {
        milestones.max { $0.achievedAt < $1.achievedAt }?.kind
    }

    private var shown: [JourneyMilestoneKind] {
        let all = JourneyMilestoneKind.trophyOrder
        return category == .all ? all : all.filter { $0.trophyCategory == category }
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10, alignment: .top), count: 4)

    var body: some View {
        GameLayerReader { _ in
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionEyebrow(text: "Trophies")
                    Spacer()
                    Text("\(earned.intersection(JourneyMilestoneKind.trophyOrder).count) / \(JourneyMilestoneKind.trophyOrder.count)")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .foregroundStyle(theme.game(.milestone))
                        .background(theme.game(.milestone).opacity(0.15), in: .capsule)
                }

                if let next {
                    closest(next)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(GameTrophyCategory.allCases) { option in
                            AtheviaChoiceChip(title: option.displayName, isSelected: option == category) {
                                category = option
                            }
                            .frame(width: 70)
                        }
                    }
                }

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(shown, id: \.self) { kind in
                        tile(kind)
                    }
                }
            }
        }
    }

    private func closest(_ progress: GameMilestoneProgress) -> some View {
        Card(gamingRole: .hero) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("CLOSEST")
                        .font(.caption2.weight(.bold))
                        .kerning(0.6)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    Spacer()
                    Text("\(Int((progress.fraction * 100).rounded(.down)))%")
                        .font(.caption.weight(.semibold).monospacedDigit())
                }
                HStack(spacing: 10) {
                    DisciplineBadge(discipline: progress.sport.discipline, size: 34)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(progress.kind.displayName)
                            .font(.subheadline.weight(.semibold))
                        Text("Best so far \(TrainingFormatter.distance(meters: progress.bestMeters)). Your plan builds toward it.")
                            .font(.caption)
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                }
                GameProgressBar(fraction: progress.fraction, tint: progress.sport.discipline.themedTint(theme))
            }
        }
    }

    private func tile(_ kind: JourneyMilestoneKind) -> some View {
        let isEarned = earned.contains(kind)
        let isLatest = kind == latest
        let tint = kind.trophyDiscipline?.themedTint(theme) ?? theme.game(.milestone)
        return VStack(spacing: 5) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(isEarned ? (isLatest ? theme.game(.milestone) : tint.opacity(0.2)) : Color.clear)
                if !isEarned {
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .strokeBorder(AtheviaAdaptiveStyle(.separator, gaming: .border), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                Image(systemName: isEarned ? kind.trophySymbol : "lock.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(
                        isEarned
                            ? AnyShapeStyle(isLatest ? theme.game(.onLevelTile) : tint)
                            : AnyShapeStyle(AtheviaAdaptiveStyle(.tertiary, gaming: .secondaryText))
                    )
            }
            .frame(width: 50, height: 50)
            .opacity(isEarned ? 1 : 0.75)

            Text(kind.displayName)
                .font(.caption2.weight(.semibold))
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .foregroundStyle(isEarned ? AnyShapeStyle(.primary) : AnyShapeStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText)))
                .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.displayName), \(isEarned ? "earned" : "locked")")
    }
}
