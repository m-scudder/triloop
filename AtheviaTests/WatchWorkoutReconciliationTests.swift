import Foundation
import Testing

@testable import Athevia

@Suite("Watch workout reconciliation")
@MainActor
struct WatchWorkoutReconciliationTests {
    @Test("Athevia Watch UUID wins over duration heuristics")
    func exactIdentityWins() {
        let calendar = Calendar(identifier: .gregorian)
        let plannedDate = Date(timeIntervalSince1970: 1_800_000_000)
        let workoutID = UUID()

        let planned = PlannedWorkout(
            id: workoutID,
            date: plannedDate,
            discipline: .running,
            title: "Long Run",
            prescribedDurationSeconds: 3_600
        )

        // Recorded on the planned day: the Watch ID never moves an activity
        // across dates. Two minutes against a one-hour prescription is far
        // outside the duration heuristic, so only the ID can make this match.
        let imported = ImportedWorkout(
            healthKitUUID: UUID(),
            sport: .running,
            startDate: plannedDate,
            endDate: plannedDate.addingTimeInterval(120),
            duration: 120,
            distanceMeters: 200,
            plannedWorkoutID: workoutID,
            source: "com.mayankagarwal.athevia.watchkitapp"
        )

        let result = WorkoutMatcher(calendar: calendar).match(
            planned: [planned],
            with: [imported],
            asOf: imported.endDate.addingTimeInterval(60)
        )

        #expect(result.matches.count == 1)
        #expect(result.matches.first?.planned.id == workoutID)
        #expect(result.matches.first?.imported.plannedWorkoutID == workoutID)
        #expect(result.matches.first?.dayOffset == 0)
        #expect(result.unmatchedImported.isEmpty)
    }

    @Test("Watch structured adherence overrides duration completion")
    func structuredAdherenceWins() {
        let workoutID = UUID()
        let date = Date(timeIntervalSince1970: 1_800_000_000)

        let planned = PlannedWorkout(
            id: workoutID,
            date: date,
            discipline: .running,
            title: "Intervals",
            prescribedDurationSeconds: 600
        )

        let imported = ImportedWorkout(
            healthKitUUID: UUID(),
            sport: .running,
            startDate: date,
            endDate: date.addingTimeInterval(600),
            duration: 600,
            distanceMeters: 2_000,
            plannedWorkoutID: workoutID,
            prescriptionCompletion: 0.4,
            completedPrescriptionSteps: 2,
            totalPrescriptionSteps: 5,
            source: "com.mayankagarwal.athevia.watchkitapp"
        )

        #expect(abs(planned.completionRatio(for: imported) - 0.4) < 0.0001)
    }

}
