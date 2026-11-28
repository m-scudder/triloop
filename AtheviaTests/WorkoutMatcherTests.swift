import Foundation
import Testing

@testable import Athevia

@Suite("Workout matching")
struct WorkoutMatcherTests {

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }

    private func monday() -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 8
        components.day = 17
        return calendar.date(from: components) ?? .now
    }

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        let start = calendar.date(byAdding: .day, value: offset, to: monday()) ?? monday()
        return calendar.date(byAdding: .hour, value: hour, to: start) ?? start
    }

    private func activity(
        _ sport: Sport,
        at date: Date,
        duration: TimeInterval = 1680,
        distance: Double? = nil
    ) -> ImportedWorkout {
        ImportedWorkout(
            healthKitUUID: UUID(),
            sport: sport,
            startDate: date,
            endDate: date.addingTimeInterval(duration),
            duration: duration,
            distanceMeters: distance
        )
    }

    private func plan() -> WeeklyPlan {
        SeedWeekOne.makePlan(startDate: monday(), calendar: calendar)
    }

    private func matcher(toleranceDays: Int = 1) -> WorkoutMatcher {
        WorkoutMatcher(calendar: calendar, toleranceDays: toleranceDays)
    }

    @Test("A run on the planned day matches that session")
    func sameDayMatch() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [activity(.running, at: day(0))],
            asOf: day(7)
        )

        #expect(result.matches.count == 1)
        #expect(result.matches.first?.planned.discipline == .running)
        #expect(result.matches.first?.dayOffset == 0)
        #expect(result.unmatchedImported.isEmpty)
    }

    @Test("A different sport never matches")
    func sportMustAgree() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [activity(.cycling, at: day(0))],
            asOf: day(7)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 1)
    }

    @Test("Rest and recovery days are never matched")
    func restDaysAreIgnored() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [activity(.running, at: day(2))],
            asOf: day(7)
        )

        #expect(result.matches.allSatisfy { $0.planned.discipline.isTrainingSession })
        #expect(result.unmatchedPlanned.allSatisfy { $0.discipline.isTrainingSession })
    }

    @Test("Each activity is claimed by at most one session")
    func matchingIsOneToOne() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [
                activity(.running, at: day(0, hour: 7)),
                activity(.running, at: day(0, hour: 18))
            ],
            asOf: day(7)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 2)
    }

    @Test("An adjacent-day session without a plan identifier stays unmatched")
    func toleranceAllowsSlippage() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [activity(.swimming, at: day(2))],
            asOf: day(7)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 1)
    }

    @Test("Nothing matches outside the tolerance window")
    func beyondToleranceIsUnmatched() {
        let plan = plan()
        let result = matcher(toleranceDays: 0).match(
            planned: plan.orderedWorkouts,
            with: [activity(.swimming, at: day(2))],
            asOf: day(7)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 1)
    }

    @Test("An activity cannot complete a session whose day has not arrived")
    func futureSessionsAreNotMatched() {
        let plan = plan()
        // Cycling is planned for day 5; the athlete rides on day 4.
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [activity(.cycling, at: day(4), duration: 1800)],
            asOf: day(4, hour: 12)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 1)
    }

    @Test("Yesterday's unrelated activity cannot complete today's session")
    func yesterdaysActivityMatchesOnTheDay() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [activity(.cycling, at: day(4), duration: 1800)],
            asOf: day(5, hour: 12)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 1)
    }


    @Test("Watch workout ID cannot move an activity onto another day")
    func exactWatchIDStillRequiresRecordedDay() throws {
        let plan = plan()
        let swim = try #require(plan.orderedWorkouts.first { $0.discipline == .swimming })
        let actualStart = calendar.date(byAdding: .day, value: -1, to: swim.date) ?? swim.date

        let imported = ImportedWorkout(
            healthKitUUID: UUID(),
            sport: .swimming,
            startDate: actualStart,
            endDate: actualStart.addingTimeInterval(1_200),
            duration: 1_200,
            distanceMeters: 500,
            plannedWorkoutID: swim.id
        )

        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [imported],
            asOf: day(7)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.map(\.healthKitUUID) == [imported.healthKitUUID])
        #expect(result.unmatchedPlanned.contains { $0.id == swim.id })
    }


    @Test("Watch IDs cannot cross dates for run cycle or multisport")
    func exactWatchIDDateGuardAppliesAcrossDisciplines() {
        let planned: [PlannedWorkout] = [
            PlannedWorkout(
                date: day(1),
                discipline: .running,
                title: "Run",
                prescribedDurationSeconds: 1_800
            ),
            PlannedWorkout(
                date: day(1),
                discipline: .cycling,
                title: "Cycle",
                prescribedDurationSeconds: 1_800
            ),
            PlannedWorkout(
                date: day(1),
                discipline: .multisport,
                title: "Brick",
                prescribedDurationSeconds: 2_700
            )
        ]

        let imported: [ImportedWorkout] = [
            ImportedWorkout(
                healthKitUUID: UUID(),
                sport: .running,
                startDate: day(0),
                endDate: day(0).addingTimeInterval(1_800),
                duration: 1_800,
                plannedWorkoutID: planned[0].id
            ),
            ImportedWorkout(
                healthKitUUID: UUID(),
                sport: .cycling,
                startDate: day(0),
                endDate: day(0).addingTimeInterval(1_800),
                duration: 1_800,
                plannedWorkoutID: planned[1].id
            ),
            ImportedWorkout(
                healthKitUUID: UUID(),
                sport: .cycling,
                startDate: day(0),
                endDate: day(0).addingTimeInterval(2_700),
                duration: 2_700,
                metrics: RecordedMetrics(
                    multisportSegments: [
                        RecordedMultisportSegment(
                            sport: .cycling,
                            durationSeconds: 1_800,
                            distanceMeters: 10_000
                        ),
                        RecordedMultisportSegment(
                            sport: .running,
                            durationSeconds: 900,
                            distanceMeters: 2_500
                        )
                    ]
                ),
                plannedWorkoutID: planned[2].id
            )
        ]

        let result = matcher().match(
            planned: planned,
            with: imported,
            asOf: day(2)
        )

        #expect(result.matches.isEmpty)
        #expect(result.unmatchedImported.count == 3)
        #expect(result.unmatchedPlanned.count == 3)
    }

    @Test("A full week of training matches every session")
    func aFullWeekMatches() {
        let plan = plan()
        let result = matcher().match(
            planned: plan.orderedWorkouts,
            with: [
                activity(.running, at: day(0)),
                activity(.swimming, at: day(1), distance: 300),
                activity(.cycling, at: day(2), duration: 1800),
                activity(.running, at: day(3)),
                activity(.swimming, at: day(4), distance: 300),
                activity(.cycling, at: day(5), duration: 1800)
            ],
            asOf: day(7)
        )

        #expect(result.matches.count == 6)
        #expect(result.unmatchedPlanned.isEmpty)
        #expect(result.unmatchedImported.isEmpty)
    }

    @Test func consecutiveDaysPreferActualRecordingDayEvenWhenImportIsDelayed() {
        let yesterday = PlannedWorkout(date: day(0), discipline: .running, title: "Run", prescribedDurationSeconds: 1800)
        let today = PlannedWorkout(date: day(1), discipline: .running, title: "Run", prescribedDurationSeconds: 1800)
        let result = matcher().match(planned: [today, yesterday], with: [activity(.running, at: day(0), duration: 1800)], asOf: day(7))
        #expect(result.matches.first?.planned.id == yesterday.id)
        #expect(result.unmatchedPlanned.map(\.id) == [today.id])
    }

    @Test func manualAndGeneratedWithSimilarTargetsRemainAmbiguous() {
        let prescribed = PlannedWorkout(date: day(0), discipline: .running, title: "Run", prescribedDurationSeconds: 1800)
        let manual = PlannedWorkout(date: day(0), discipline: .running, title: "My run", prescribedDurationSeconds: 1740, origin: .custom)
        let result = matcher().match(planned: [prescribed, manual], with: [activity(.running, at: day(0), duration: 1800)], asOf: day(7))
        #expect(result.matches.isEmpty)
    }

    @Test func distinctDurationsIdentifyManualWorkoutWithoutFavoringGenerated() {
        let prescribed = PlannedWorkout(date: day(0), discipline: .running, title: "Run", prescribedDurationSeconds: 3600)
        let manual = PlannedWorkout(date: day(0), discipline: .running, title: "My run", prescribedDurationSeconds: 1200, origin: .custom)
        let result = matcher().match(planned: [prescribed, manual], with: [activity(.running, at: day(0), duration: 1200)], asOf: day(7))
        #expect(result.matches.first?.planned.id == manual.id)
    }

    @Test func alreadyLinkedOrSkippedSessionsCannotClaimAnotherActivity() {
        let prescribed = PlannedWorkout(date: day(0), discipline: .running, title: "Run", prescribedDurationSeconds: 1800)
        prescribed.attach(ImportedWorkoutSummary(activity(.running, at: day(0), duration: 1800)))
        let skipped = PlannedWorkout(date: day(0), discipline: .running, title: "Skip", prescribedDurationSeconds: 1800, status: .skipped)
        let result = matcher().match(planned: [prescribed, skipped], with: [activity(.running, at: day(0, hour: 18), duration: 1800)], asOf: day(7))
        #expect(result.matches.isEmpty)
    }
}

@Suite("Completion from imported data")
struct CompletionRatioTests {

    private func workout(_ discipline: Discipline) -> PlannedWorkout {
        let parameters = TrainingParameters()
        switch discipline {
        case .running:
            return PrescribedSessions.runWalk(on: .now, parameters: parameters)
        case .swimming:
            return PrescribedSessions.techniqueSwim(on: .now, parameters: parameters)
        default:
            return PrescribedSessions.easyRide(on: .now, parameters: parameters)
        }
    }

    private func activity(_ sport: Sport, duration: TimeInterval, distance: Double? = nil) -> ImportedWorkout {
        ImportedWorkout(
            healthKitUUID: UUID(),
            sport: sport,
            startDate: .now,
            endDate: Date.now.addingTimeInterval(duration),
            duration: duration,
            distanceMeters: distance
        )
    }

    @Test("Running completion is judged on duration")
    func runningUsesDuration() {
        let run = workout(.running)

        #expect(run.completionRatio(for: activity(.running, duration: 1680)) == 1.0)
        #expect(run.completionRatio(for: activity(.running, duration: 840)) == 0.5)
    }

    @Test("Swimming completion is judged on distance")
    func swimmingUsesDistance() {
        let swim = workout(.swimming)

        #expect(swim.completionRatio(for: activity(.swimming, duration: 600, distance: 300)) == 1.0)
        #expect(swim.completionRatio(for: activity(.swimming, duration: 600, distance: 150)) == 0.5)
    }

    @Test("Doing more than prescribed is still full completion")
    func overCompletionIsClamped() {
        let ride = workout(.cycling)

        #expect(ride.completionRatio(for: activity(.cycling, duration: 5400)) == 1.0)
    }

    @Test("A swim with no recorded distance is not judged a failure")
    func missingMetricsDoNotPenalise() {
        let swim = workout(.swimming)

        #expect(swim.completionRatio(for: activity(.swimming, duration: 600)) == 1.0)
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .gmt
        return calendar
    }

    private func day(_ offset: Int, hour: Int = 9) -> Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 8
        components.day = 17
        let monday = calendar.date(from: components) ?? .now
        let start = calendar.date(byAdding: .day, value: offset, to: monday) ?? monday
        return calendar.date(byAdding: .hour, value: hour, to: start) ?? start
    }

    private func activity(
        _ sport: Sport,
        at date: Date,
        duration: TimeInterval,
        distance: Double? = nil
    ) -> ImportedWorkout {
        ImportedWorkout(
            healthKitUUID: UUID(),
            sport: sport,
            startDate: date,
            endDate: date.addingTimeInterval(duration),
            duration: duration,
            distanceMeters: distance
        )
    }

    private func matcher(toleranceDays: Int = 1) -> WorkoutMatcher {
        WorkoutMatcher(calendar: calendar, toleranceDays: toleranceDays)
    }


    @Test("Distance-bound running completion is judged on distance")
    func distanceBoundRunningUsesDistance() {
        let run = PlannedWorkout(
            date: .now,
            discipline: .running,
            title: "Distance Run",
            targetDistanceMeters: 3_000,
            steps: [
                WorkoutStep(
                    order: 0,
                    kind: .warmUp,
                    title: "Warm up",
                    durationSeconds: 5 * 60,
                    targetIntensity: .veryEasy
                ),
                WorkoutStep(
                    order: 1,
                    kind: .work,
                    title: "Easy run",
                    distanceMeters: 3_000,
                    targetIntensity: .easy
                ),
                WorkoutStep(
                    order: 2,
                    kind: .cooldown,
                    title: "Cool down",
                    durationSeconds: 5 * 60,
                    targetIntensity: .veryEasy
                )
            ]
        )

        #expect(
            run.completionRatio(
                for: activity(.running, duration: 1_800, distance: 1_500)
            ) == 0.5
        )
        #expect(
            run.completionRatio(
                for: activity(.running, duration: 600, distance: 3_000)
            ) == 1.0
        )
    }

    @Test("Time-bound swimming completion is judged on duration")
    func timeBoundSwimmingUsesDuration() {
        let swim = PlannedWorkout(
            date: .now,
            discipline: .swimming,
            title: "Timed Swim",
            prescribedDurationSeconds: 30 * 60,
            steps: [
                WorkoutStep(
                    order: 0,
                    kind: .work,
                    title: "Timed swim",
                    durationSeconds: 30 * 60,
                    targetIntensity: .easy
                )
            ]
        )

        #expect(
            swim.completionRatio(
                for: activity(.swimming, duration: 15 * 60, distance: 2_000)
            ) == 0.5
        )
        #expect(
            swim.completionRatio(
                for: activity(.swimming, duration: 30 * 60, distance: 100)
            ) == 1.0
        )
    }

    @Test("Distance-bound run matching ignores partial warmup duration")
    func distanceBoundRunMatchingUsesDistanceTarget() {
        let planned = PlannedWorkout(
            date: day(0),
            discipline: .running,
            title: "Distance Run",
            targetDistanceMeters: 5_000,
            steps: [
                WorkoutStep(
                    order: 0,
                    kind: .warmUp,
                    title: "Warm up",
                    durationSeconds: 5 * 60
                ),
                WorkoutStep(
                    order: 1,
                    kind: .work,
                    title: "Run",
                    distanceMeters: 5_000
                ),
                WorkoutStep(
                    order: 2,
                    kind: .cooldown,
                    title: "Cool down",
                    durationSeconds: 5 * 60
                )
            ]
        )

        let imported = activity(
            .running,
            at: day(0),
            duration: 35 * 60,
            distance: 5_000
        )

        let result = matcher().match(
            planned: [planned],
            with: [imported],
            asOf: day(1)
        )

        #expect(result.matches.count == 1)
        #expect(result.matches.first?.planned.id == planned.id)
    }

}

@Suite("Health data provider contract")
struct HealthDataProvidingTests {

    @Test("Workouts outside the window are excluded")
    func windowIsRespected() async throws {
        let now = Date(timeIntervalSince1970: 1_787_000_000)
        let provider = StubHealthDataProvider(
            stored: [
                ImportedWorkout(
                    healthKitUUID: UUID(), sport: .running,
                    startDate: now, endDate: now.addingTimeInterval(1800), duration: 1800
                ),
                ImportedWorkout(
                    healthKitUUID: UUID(), sport: .cycling,
                    startDate: now.addingTimeInterval(-10 * 86_400),
                    endDate: now.addingTimeInterval(-10 * 86_400 + 1800), duration: 1800
                )
            ]
        )

        let recent = try await provider.workouts(from: now.addingTimeInterval(-86_400), to: now)

        #expect(recent.count == 1)
        #expect(recent.first?.sport == .running)
    }

    @Test("Reading without authorization fails rather than returning nothing")
    func unauthorizedReadThrows() async {
        let provider = StubHealthDataProvider(status: .denied)

        await #expect(throws: HealthDataError.notAuthorized) {
            try await provider.workouts(from: .distantPast, to: .distantFuture)
        }
    }
}
