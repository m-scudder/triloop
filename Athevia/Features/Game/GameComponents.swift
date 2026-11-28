import SwiftUI

// Shared game-layer views. Every colour comes from `theme.game(_:)` or the
// existing adaptive styles, so `GameColors` stays the single source.
// In Gaming the views use the bolder arcade treatment; in Classic they stay
// quiet and native, matching `Card`, `StatTile` and `SectionEyebrow`.

/// Reads the athlete's Game layer preference.
struct GameLayerReader<Content: View>: View {
    @AppStorage(GameLayerMode.preferenceKey) private var rawMode = GameLayerMode.default.rawValue
    @ViewBuilder var content: (GameLayerMode) -> Content

    var body: some View {
        let mode = GameLayerMode.resolve(rawMode)
        if mode.showsGame {
            content(mode)
        }
    }
}

/// Horizontal fill bar. Taller and rounder in Gaming.
struct GameProgressBar: View {
    @Environment(\.atheviaTheme) private var theme
    let fraction: Double
    var tint: Color?

    var body: some View {
        let height: CGFloat = theme.isGaming ? 5 : 4
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(AtheviaAdaptiveStyle(.fill.tertiary, gaming: .raisedSurface))
                Capsule()
                    .fill(tint ?? theme.game(.xp))
                    .frame(width: max(proxy.size.width * min(max(fraction, 0), 1), height))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// The square level number. Lime tile with a hard shadow in Gaming.
struct GameLevelTile: View {
    @Environment(\.atheviaTheme) private var theme
    let level: Int
    var size: CGFloat = 34

    var body: some View {
        Text("\(level)")
            .font(.system(size: size * 0.48, weight: GamingStyle.emphasisWeight, design: theme.isGaming ? GamingStyle.headingDesign : .rounded).monospacedDigit())
            .foregroundStyle(theme.game(.onLevelTile))
            .frame(width: size, height: size)
            .background {
                RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
                    .fill(theme.game(.levelTile))
                    .shadow(color: theme.isGaming && GamingStyle.primaryButtonDepth > 0 ? theme.palette.accentEdge : .clear, radius: 0, y: GamingStyle.primaryButtonDepth)
            }
            .accessibilityHidden(true)
    }
}

/// "6 wk" with a flame, and the shields beside it in Gaming.
struct GameStreakLabel: View {
    @Environment(\.atheviaTheme) private var theme
    let weeks: Int
    var shields: Int = 0

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .foregroundStyle(theme.game(.streak))
            Text("\(weeks) wk")
                .font(.caption.weight(.semibold).monospacedDigit())
            if theme.isGaming, shields > 0 {
                Image(systemName: "shield.fill")
                    .font(.caption2)
                    .foregroundStyle(theme.game(.shield))
                Text("\(shields)")
                    .font(.caption2.weight(.semibold).monospacedDigit())
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(weeks) week streak" + (shields > 0 ? ", \(shields) shields" : ""))
    }
}

/// Level, XP and streak on one line, used inside the Home week card.
struct GameLevelRow: View {
    @Environment(\.atheviaTheme) private var theme
    let state: GameState
    let mode: GameLayerMode

    var body: some View {
        HStack(spacing: 10) {
            if theme.isGaming {
                GameLevelTile(level: state.level.level, size: 30)
            }
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(theme.isGaming ? state.level.rank.displayName : "Level \(state.level.level)")
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 6)
                    if mode.showsXP, !state.level.isMaximum {
                        Text("\(state.level.xpIntoLevel.formatted()) / \(state.level.xpForNextLevel.formatted()) XP")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                }
                GameProgressBar(fraction: state.level.fraction)
            }
            GameStreakLabel(weeks: state.streakWeeks, shields: state.shields)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Level \(state.level.level), \(state.level.rank.displayName). \(state.streakWeeks) week streak.")
    }
}

/// Seven days with what happened on each. Rest days read as wins, not gaps.
struct GameWeekDayStrip: View {
    @Environment(\.atheviaTheme) private var theme
    let days: [GameDay]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(days, id: \.date) { day in
                VStack(spacing: 3) {
                    Text(day.date.formatted(.dateTime.weekday(.narrow)))
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    marker(day.state)
                        .frame(width: 24, height: 24)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(day.date.formatted(.dateTime.weekday(.wide))), \(label(day.state))")
            }
        }
    }

    @ViewBuilder
    private func marker(_ state: GameDayState) -> some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        switch state {
        case .done:
            Image(systemName: "checkmark")
                .font(.caption2.weight(.bold))
                .foregroundStyle(theme.game(.onLevelTile))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(theme.game(.levelTile), in: shape)
        case .restKept, .rest:
            Image(systemName: "moon.fill")
                .font(.system(size: 9))
                .foregroundStyle(theme.game(.restKept))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(shape.strokeBorder(theme.game(.restKept), style: StrokeStyle(lineWidth: 1, dash: [2.5, 2])))
        case .today:
            Circle()
                .fill(AtheviaAdaptiveStyle(.primary, gaming: .highlight))
                .frame(width: 6, height: 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(shape.strokeBorder(AtheviaAdaptiveStyle(.primary, gaming: .highlight), lineWidth: 1.5))
        case .planned, .missed, .restBroken:
            Circle()
                .fill(AtheviaAdaptiveStyle(.tertiary, gaming: .secondaryText))
                .frame(width: 4, height: 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(AtheviaAdaptiveStyle(.fill.tertiary, gaming: .raisedSurface), in: shape)
        case .empty:
            Color.clear
        }
    }

    private func label(_ state: GameDayState) -> String {
        switch state {
        case .done: "done"
        case .restKept: "rest day kept"
        case .rest: "rest day"
        case .restBroken: "rest day"
        case .today: "today"
        case .planned: "planned"
        case .missed: "not completed"
        case .empty: "nothing planned"
        }
    }
}

/// Small "+10" figure for prompts that earn XP.
struct GameXPChip: View {
    @Environment(\.atheviaTheme) private var theme
    let xp: Int

    var body: some View {
        Text("+\(xp)")
            .font(.caption2.weight(.semibold).monospacedDigit())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .foregroundStyle(theme.isGaming ? theme.game(.xp) : Color.secondary)
            .background(
                theme.isGaming ? theme.game(.xp).opacity(0.14) : Color.secondary.opacity(0.12),
                in: .capsule
            )
            .accessibilityLabel("Earns \(xp) XP")
    }
}

/// What today's workout earns, under the coaching cue.
struct GameSessionRewardLine: View {
    @Environment(\.atheviaTheme) private var theme
    let preview: GameSessionPreview

    var body: some View {
        GameLayerReader { mode in
            if mode.showsXP {
                content
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .foregroundStyle(theme.game(.star))
                Text("+\(preview.xp) XP")
                    .fontWeight(.semibold)
                if preview.isKeySession {
                    Text("· Key session")
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                }
            }
            if preview.effortBonus > 0 {
                Text("+\(preview.effortBonus) more if your effort stays on target")
                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
            }
        }
        .font(.caption)
        .padding(theme.isGaming ? 10 : 0)
        .frame(maxWidth: theme.isGaming ? CGFloat.infinity : nil, alignment: .leading)
        .background {
            if theme.isGaming {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(theme.palette.color(.raisedSurface))
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Line-by-line XP after a workout.
struct GameAwardCard: View {
    @Environment(\.atheviaTheme) private var theme
    let award: GameSessionAward
    let level: GameLevel?
    var pendingReportXP: Int = 0

    var body: some View {
        GameLayerReader { mode in
            if mode.showsXP, !award.isEmpty {
                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            SectionEyebrow(text: "XP earned")
                            Spacer()
                            Text("+\(award.total)")
                                .font(theme.isGaming ? .system(.title2, design: GamingStyle.headingDesign, weight: GamingStyle.emphasisWeight) : .headline)
                                .monospacedDigit()
                                .foregroundStyle(theme.isGaming ? theme.game(.xp) : Color.primary)
                        }
                        ForEach(Array(award.lines.enumerated()), id: \.offset) { _, line in
                            HStack {
                                Text(line.reason.displayName)
                                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                                Spacer()
                                Text("+\(line.xp)")
                                    .fontWeight(.semibold)
                                    .monospacedDigit()
                            }
                            .font(.subheadline)
                        }
                        if let level {
                            Divider()
                            HStack(spacing: 8) {
                                Text("Level \(level.level)")
                                    .font(.caption.weight(.semibold))
                                GameProgressBar(fraction: level.fraction)
                                if !level.isMaximum {
                                    Text("\(level.xpToNextLevel) to Level \(level.level + 1)")
                                        .font(.caption2.monospacedDigit())
                                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                                }
                            }
                        }
                        if pendingReportXP > 0 {
                            Text("Add your report for +\(pendingReportXP) more.")
                                .font(.caption)
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                        }
                    }
                }
            }
        }
    }
}

/// Three stars, earned ones filled.
struct GameStarRow: View {
    @Environment(\.atheviaTheme) private var theme
    let count: Int
    var size: Font = .subheadline

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { index in
                Image(systemName: "star.fill")
                    .foregroundStyle(theme.game(index < count ? .star : .starEmpty))
            }
        }
        .font(size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(count) of 3 stars")
    }
}

/// The week review's three stars, explained, plus the streak.
struct GameWeekStarsCard: View {
    @Environment(\.atheviaTheme) private var theme
    let stars: GameWeekStars
    let showedUpDetail: String
    let effortDetail: String
    let restDetail: String
    let streakWeeks: Int
    let shields: Int

    var body: some View {
        GameLayerReader { _ in
            Card {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(stars.showedUp ? "Week cleared" : "This week")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        GameStarRow(count: stars.count, size: theme.isGaming ? .title3 : .subheadline)
                    }
                    starLine("Showed up", detail: showedUpDetail, earned: stars.showedUp)
                    starLine("Kept the effort", detail: effortDetail, earned: stars.keptEffort)
                    starLine("Recovered", detail: restDetail, earned: stars.recovered)
                    Divider()
                    HStack(spacing: 10) {
                        Image(systemName: "shield.fill")
                            .font(.title3)
                            .foregroundStyle(theme.game(.shield))
                        VStack(alignment: .leading, spacing: 1) {
                            Text("\(streakWeeks)-week streak")
                                .font(.subheadline.weight(.semibold))
                            Text(shields == 1 ? "1 shield ready for a missed week" : "\(shields) shields ready for missed weeks")
                                .font(.caption)
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                        }
                    }
                }
            }
        }
    }

    private func starLine(_ title: String, detail: String, earned: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "star.fill")
                .font(.caption)
                .foregroundStyle(theme.game(earned ? .star : .starEmpty))
            Text(title)
                .font(.subheadline)
            Spacer(minLength: 8)
            Text(detail)
                .font(.caption)
                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}

/// Level, streak, shields and milestone count at the top of Progress.
struct GameLevelCard: View {
    @Environment(\.atheviaTheme) private var theme
    let state: GameState
    let milestoneCount: Int

    var body: some View {
        GameLayerReader { mode in
            Card(gamingRole: .hero) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        GameLevelTile(level: state.level.level, size: theme.isGaming ? 46 : 40)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack(alignment: .firstTextBaseline) {
                                Text("Level \(state.level.level) · \(state.level.rank.displayName)")
                                    .font(.headline)
                                Spacer(minLength: 6)
                                if mode.showsXP, !state.level.isMaximum {
                                    Text("\(state.level.xpIntoLevel.formatted()) / \(state.level.xpForNextLevel.formatted()) XP")
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                                }
                            }
                            GameProgressBar(fraction: state.level.fraction)
                        }
                    }
                    HStack {
                        StatTile(value: "\(state.streakWeeks) wk", label: "Streak")
                        StatTile(value: "\(state.shields)", label: "Shields")
                        StatTile(value: "\(milestoneCount)", label: "Milestones")
                    }
                }
            }
        }
    }
}

/// The closest unreached milestone and how far along the athlete is.
struct GameNextMilestoneCard: View {
    @Environment(\.atheviaTheme) private var theme
    let progress: GameMilestoneProgress

    var body: some View {
        GameLayerReader { _ in
            VStack(alignment: .leading, spacing: 10) {
                SectionEyebrow(text: "Next milestone")
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 12) {
                            DisciplineBadge(discipline: progress.sport.discipline, size: 38)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(progress.kind.displayName)
                                    .font(.subheadline.weight(.semibold))
                                Text("Best so far \(TrainingFormatter.distance(meters: progress.bestMeters))")
                                    .font(.caption)
                                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                            }
                            Spacer(minLength: 8)
                            Text("\(Int((progress.fraction * 100).rounded(.down)))%")
                                .font(.subheadline.weight(.semibold).monospacedDigit())
                        }
                        GameProgressBar(fraction: progress.fraction, tint: progress.sport.discipline.themedTint(theme))
                        Text("\(TrainingFormatter.distance(meters: progress.targetMeters - progress.bestMeters)) to go. Your plan builds toward it.")
                            .font(.caption)
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                }
            }
        }
    }
}

/// Onboarding's last step: the plan itself is the first thing achieved.
struct GameSessionZeroCard: View {
    @Environment(\.atheviaTheme) private var theme

    var body: some View {
        GameLayerReader { mode in
            let level = GameEngine().level(forXP: GameRules().planBuiltXP)
            Card(gamingRole: .hero) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Session 0 complete", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(AtheviaAdaptiveStyle(.green, gaming: .success))
                        Spacer()
                        if mode.showsXP {
                            GameXPChip(xp: GameRules().planBuiltXP)
                        }
                    }
                    Text("Your plan is built. That's the first step on the way to your goal.")
                        .font(.subheadline)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    HStack(spacing: 8) {
                        Text("Level 1")
                            .font(.caption.weight(.semibold))
                        GameProgressBar(fraction: level.fraction)
                        if mode.showsXP {
                            Text("\(level.xpIntoLevel) / \(level.xpForNextLevel)")
                                .font(.caption2.monospacedDigit())
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                        }
                    }
                }
            }
        }
    }
}

/// Gaming's end-of-workout screen: big XP, the tally, level and the week.
struct GameSessionClearedView: View {
    @Environment(\.atheviaTheme) private var theme
    let award: GameSessionAward
    let level: GameLevel
    let weekLine: String?
    var pendingReportXP: Int = 0
    let activeTime: String

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 6) {
                Text("SESSION CLEARED")
                    .font(.caption2.weight(.semibold))
                    .kerning(1.6)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .foregroundStyle(theme.game(.xp))
                    .background(theme.game(.xp).opacity(0.14), in: .capsule)
                    .overlay(Capsule().strokeBorder(theme.game(.xp).opacity(0.4), lineWidth: 1))
                Text("+\(award.total)")
                    .font(.system(size: 60, weight: .medium, design: GamingStyle.headingDesign).monospacedDigit())
                    .foregroundStyle(theme.game(.xp))
                    .contentTransition(.numericText())
                Text("XP earned · \(activeTime) active")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
            }
            .accessibilityElement(children: .combine)

            Card {
                VStack(spacing: 7) {
                    ForEach(Array(award.lines.enumerated()), id: \.offset) { _, line in
                        HStack {
                            Text(line.reason.displayName)
                            Spacer()
                            Text("+\(line.xp)")
                                .fontWeight(GamingStyle.emphasisWeight)
                                .monospacedDigit()
                                .foregroundStyle(theme.game(.xp))
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                    if pendingReportXP > 0 {
                        Divider()
                        HStack {
                            Text("Add your report")
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                            Spacer()
                            Text("+\(pendingReportXP)")
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                                .monospacedDigit()
                        }
                        .font(.subheadline.weight(.semibold))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(level.isMaximum ? "Level \(level.level)" : "Level \(level.level) → \(level.level + 1)")
                        .font(.caption.weight(.bold))
                    Spacer()
                    if !level.isMaximum {
                        Text("\(level.xpIntoLevel.formatted()) / \(level.xpForNextLevel.formatted())")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                }
                GameProgressBar(fraction: level.fraction)
            }

            if let weekLine {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(theme.game(.streak))
                    Text(weekLine)
                        .font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                }
            }
        }
    }
}

struct GameSideQuest: Identifiable, Equatable {
    let id: String
    let title: String
    let xp: Int
    let isDone: Bool
}

/// Small extra actions for today that earn XP. Built only from real state.
struct GameSideQuestsCard: View {
    @Environment(\.atheviaTheme) private var theme
    let quests: [GameSideQuest]

    var body: some View {
        GameLayerReader { mode in
            if !quests.isEmpty {
                Card(padding: 12) {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack {
                            SectionEyebrow(text: "Side quests")
                            Spacer()
                            Text("\(quests.filter(\.isDone).count) / \(quests.count)")
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                        }
                        .padding(.bottom, 6)
                        ForEach(Array(quests.enumerated()), id: \.element.id) { index, quest in
                            if index > 0 { Divider() }
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .strokeBorder(quest.isDone ? Color.clear : theme.color(.border, classic: Color.secondary.opacity(0.4)), lineWidth: 2)
                                        .background(
                                            quest.isDone ? theme.game(.levelTile) : Color.clear,
                                            in: .rect(cornerRadius: 7)
                                        )
                                    if quest.isDone {
                                        Image(systemName: "checkmark")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(theme.game(.onLevelTile))
                                    }
                                }
                                .frame(width: 22, height: 22)
                                Text(quest.title)
                                    .font(.subheadline)
                                    .strikethrough(quest.isDone, color: .secondary)
                                Spacer(minLength: 8)
                                if mode.showsXP {
                                    Text("+\(quest.xp)")
                                        .font(.caption.weight(GamingStyle.emphasisWeight).monospacedDigit())
                                        .foregroundStyle(theme.isGaming ? theme.game(.xp) : Color.secondary)
                                }
                            }
                            .padding(.vertical, 8)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(quest.isDone ? "Done" : "Not done")
                        }
                    }
                }
            }
        }
    }
}
