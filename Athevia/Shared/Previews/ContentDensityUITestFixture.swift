#if DEBUG
import Foundation
import SwiftData

@MainActor
enum ContentDensityUITestFixture {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--content-density-ui-tests")
            || isOnboarding
            || isEventProfile
            || isOpenWaterProfile
            || isDemo
    }

    /// The portfolio recording: a made-up athlete on the last training day of
    /// week four, with everything done except today's run.
    private static var isDemo: Bool {
        ProcessInfo.processInfo.arguments.contains("--demo-recording-ui-tests")
    }

    private static var isOnboarding: Bool {
        ProcessInfo.processInfo.arguments.contains("--onboarding-ui-tests")
    }

    private static var isEventProfile: Bool {
        ProcessInfo.processInfo.arguments.contains("--event-profile-ui-tests")
    }

    private static var isOpenWaterProfile: Bool {
        ProcessInfo.processInfo.arguments.contains("--open-water-profile-ui-tests")
    }

    static func makeContainer() -> ModelContainer {
        do {
            let container = try AtheviaModelContainer.make(inMemory: true)
            if isOnboarding { return container }
            if isDemo { try insertDemo(into: container.mainContext); return container }
            let today = Calendar.current.startOfDay(for: .now)
            let start = Calendar.current.date(byAdding: .day, value: -7, to: today) ?? today
            let previous = SeedWeekOne.makePlan(startDate: start)
            let current = SeedWeekOne.makePlan(startDate: today)
            current.weekNumber = 2
            previous.status = .completed
            for workout in previous.trainingSessions {
                workout.recordCompletion(with: FeedbackDraft(
                    rpe: workout.discipline == .running ? 8 : 3,
                    painScore: workout.discipline == .running ? 3 : 0
                ))
            }
            let profile = SeedWeekOne.makeProfile(startDate: start)
            var setup = AthleteSetup()
            if isOpenWaterProfile {
                setup.objective = .event(
                    sport: .triathlon,
                    distance: EventDistance(kind: .triathlonSprint),
                    eventDate: Calendar.current.date(byAdding: .day, value: 56, to: today),
                    targetIntent: .complete
                )
                setup.baseline = AthleteBaseline(
                    running: .regular5K,
                    swimming: .continuous200Plus,
                    cycling: .sixtyPlus
                )
                setup.preferences = Sport.allCases.map {
                    SportPreference(sport: $0, sessionsPerWeek: 2)
                }
                setup.schedule = .everyDay()
            } else if isEventProfile {
                setup.objective = .event(
                    sport: .running,
                    distance: EventDistance(kind: .run5K),
                    eventDate: Calendar.current.date(byAdding: .day, value: 70, to: today),
                    targetIntent: .complete
                )
                setup.preferences = [
                    SportPreference(sport: .running, sessionsPerWeek: 3)
                ]
                setup.schedule = .everyDay()
            }
            // Keep Plan management controls testable: the seeded current week
            // needs a valid recurring schedule just like a completed onboarding
            // profile would have.
            if !isOnboarding {
                setup.schedule = .everyDay(maxDurationMinutes: 60)
            }
            setup.stage = .complete
            setup.completedAt = .now
            profile.setup = setup
            container.mainContext.insert(profile)
            container.mainContext.insert(previous)
            container.mainContext.insert(current)
            try container.mainContext.save()
            return container
        } catch {
            fatalError("Could not create the in-memory UI test fixture: \(error)")
        }
    }

    private static func insertDemo(into context: ModelContext) throws {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: today) ?? today }
        let order: [Discipline] = [.running, .swimming, .cycling, .swimming, .cycling, .running, .rest]

        var weeks: [WeeklyPlan] = []
        for back in stride(from: 3, through: 0, by: -1) {
            let first = -5 - back * 7
            var parameters = TrainingParameters()
            parameters.runIntervalSeconds = Double(90 - back * 15)
            parameters.swimTotalMeters = Double(400 - back * 25)
            parameters.rideWorkSeconds = Double(30 - back * 3) * 60
            let workouts = order.enumerated().map { offset, discipline in
                PrescribedSessions.session(discipline, on: day(first + offset), parameters: parameters)
            }
            weeks.append(WeeklyPlan(
                weekNumber: 4 - back,
                startDate: day(first),
                endDate: day(first + 6),
                status: back == 0 ? .active : .completed,
                generationReason: "Made-up week for a recording.",
                parameters: parameters,
                workouts: workouts
            ))
        }

        let profile = SeedWeekOne.makeProfile(startDate: weeks[0].startDate)
        profile.name = "Tara"
        var setup = AthleteSetup()
        setup.objective = .event(
            sport: .triathlon,
            distance: EventDistance(kind: .triathlonSprint),
            eventDate: day(56),
            targetIntent: .complete
        )
        setup.baseline = AthleteBaseline(running: .runWalk, swimming: .continuous25, cycling: .twentyToThirty)
        setup.preferences = Sport.allCases.map { SportPreference(sport: $0, sessionsPerWeek: 2) }
        setup.schedule = .everyDay(maxDurationMinutes: 60)
        setup.stage = .complete
        setup.completedAt = .now
        profile.setup = setup

        context.insert(profile)
        weeks.forEach { context.insert($0) }
        for week in weeks {
            for workout in week.trainingSessions where workout.date < today {
                workout.recordCompletion(with: FeedbackDraft(rpe: 3, painScore: 0), at: workout.date.addingTimeInterval(8 * 3600))
            }
        }
        try context.save()
    }
}
#endif