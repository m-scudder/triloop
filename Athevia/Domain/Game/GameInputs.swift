import Foundation

// Maps stored training history onto the game's value types, so the engine
// itself stays pure and testable without SwiftData.

extension GameSession {
    init(workout: PlannedWorkout) {
        let feedbackPain = workout.feedback?.painScore ?? 0
        let checkInPain = workout.recoveryCheckIn?.painScore ?? 0
        let status: GameSessionStatus = switch workout.status {
        case .planned: .planned
        case .completed: .completed
        case .skipped: .skipped
        }
        self.init(
            id: workout.id,
            date: workout.date,
            isTraining: workout.discipline.isTrainingSession,
            isPrescribed: workout.origin.isPrescribedByAthevia,
            status: status,
            plannedSeconds: workout.estimatedDurationSeconds,
            isMultisport: workout.discipline == .multisport,
            targetRPE: workout.targetRPE,
            reportedRPE: workout.feedback?.rpe,
            hasCheckIn: workout.recoveryCheckIn != nil,
            reportedSignificantPain: feedbackPain >= 4
                || checkInPain >= 4
                || workout.recoveryCheckIn?.soreness == .significant
        )
    }
}

extension GameWeek {
    init(plan: WeeklyPlan) {
        let workouts = plan.orderedWorkouts
        self.init(
            weekNumber: plan.weekNumber,
            startDate: plan.startDate,
            endDate: plan.endDate,
            sessions: workouts.filter { $0.discipline.isPlannedWorkout }.map(GameSession.init(workout:)),
            restDays: workouts.filter { $0.discipline == .rest }.map(\.date)
        )
    }
}

enum GameStateBuilder {
    /// Draft weeks are previews the athlete has not accepted, so they never score.
    static func weeks(from plans: [WeeklyPlan]) -> [GameWeek] {
        plans.filter { $0.status != .draft }.map(GameWeek.init(plan:))
    }

    static func state(plans: [WeeklyPlan], asOf now: Date = .now, engine: GameEngine = GameEngine()) -> GameState {
        let weeks = weeks(from: plans)
        return engine.state(weeks: weeks, hasPlan: !weeks.isEmpty, asOf: now)
    }

    /// What this workout earns before it is done, or nil if it cannot earn XP.
    static func preview(for workout: PlannedWorkout, engine: GameEngine = GameEngine()) -> GameSessionPreview? {
        guard let plan = workout.plan else { return nil }
        return engine.preview(for: GameSession(workout: workout), in: GameWeek(plan: plan))
    }

    /// The XP a completed workout earned, line by line.
    static func award(for workout: PlannedWorkout, engine: GameEngine = GameEngine()) -> GameSessionAward? {
        guard let plan = workout.plan else { return nil }
        return engine.award(for: GameSession(workout: workout), in: GameWeek(plan: plan))
    }

    static func stars(for plan: WeeklyPlan, asOf now: Date = .now, engine: GameEngine = GameEngine()) -> GameWeekStars {
        engine.stars(for: GameWeek(plan: plan), asOf: now)
    }
}

// MARK: - Next milestone

/// The closest milestone the athlete has not reached yet, with how far along
/// they are. Built from the same capability evidence as Journey progress.
struct GameMilestoneProgress: Equatable, Sendable {
    var kind: JourneyMilestoneKind
    var sport: Sport
    var bestMeters: Double
    var targetMeters: Double
    var fraction: Double { targetMeters > 0 ? min(bestMeters / targetMeters, 1) : 0 }
}

enum GameMilestoneFinder {
    /// Distance ladders, in order. A rung is the next goal once the athlete
    /// has any evidence in that sport and has not yet reached it.
    static let ladders: [(sport: Sport, rungs: [(JourneyMilestoneKind, Double)])] = [
        (.swimming, [(.swim100Continuous, 100), (.swim250Continuous, 250), (.swim500Continuous, 500), (.swim1KContinuous, 1_000)]),
        (.running, [(.firstFiveK, 5_000), (.first10K, 10_000), (.firstHalfMarathon, 21_097)]),
        (.cycling, [(.first20KRide, 20_000), (.first50KRide, 50_000), (.first100KRide, 100_000)])
    ]

    static func next(
        bestMeters: [Sport: Double],
        achieved: Set<JourneyMilestoneKind>
    ) -> GameMilestoneProgress? {
        var candidates: [GameMilestoneProgress] = []
        for ladder in ladders {
            let best = bestMeters[ladder.sport] ?? 0
            guard best > 0 else { continue }
            guard let rung = ladder.rungs.first(where: { !achieved.contains($0.0) && best < $0.1 }) else { continue }
            candidates.append(GameMilestoneProgress(
                kind: rung.0,
                sport: ladder.sport,
                bestMeters: best,
                targetMeters: rung.1
            ))
        }
        return candidates.max { $0.fraction < $1.fraction }
    }

    static func next(setup: AthleteSetup, plans: [WeeklyPlan], asOf now: Date = .now) -> GameMilestoneProgress? {
        let capability = AthleteCapabilityAssessmentBuilder().build(setup: setup, plans: plans, asOf: now)
        let snapshot = JourneyProgressBuilder().build(setup: setup, plans: plans, asOf: now)
        return next(
            bestMeters: [
                .running: capability.running.longestRecordedDistanceMeters,
                .cycling: capability.cycling.longestRecordedDistanceMeters,
                .swimming: capability.swimming.longestProvenContinuousMeters ?? 0
            ],
            achieved: Set(snapshot.milestones.map(\.kind))
        )
    }
}
