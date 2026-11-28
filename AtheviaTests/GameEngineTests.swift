import Foundation
import Testing

@testable import Athevia

@Suite("Game engine")
struct GameEngineTests {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    private let engine = GameEngine(calendar: GameEngineTests.calendar)
    /// Monday 2 Nov 2026, 00:00 UTC.
    private let monday = Date(timeIntervalSince1970: 1_793_577_600)

    private func day(_ offset: Int, weeks: Int = 0) -> Date {
        Self.calendar.date(byAdding: .day, value: offset + weeks * 7, to: monday)!
    }

    private func session(
        _ dayOffset: Int,
        weeks: Int = 0,
        minutes: Double? = 40,
        status: GameSessionStatus = .completed,
        prescribed: Bool = true,
        training: Bool = true,
        multisport: Bool = false,
        target: RPERange? = nil,
        rpe: Int? = nil,
        checkIn: Bool = false,
        pain: Bool = false
    ) -> GameSession {
        GameSession(
            id: UUID(),
            date: day(dayOffset, weeks: weeks),
            isTraining: training,
            isPrescribed: prescribed,
            status: status,
            plannedSeconds: minutes.map { $0 * 60 },
            isMultisport: multisport,
            targetRPE: target,
            reportedRPE: rpe,
            hasCheckIn: checkIn,
            reportedSignificantPain: pain
        )
    }

    private func week(_ index: Int, _ sessions: [GameSession], rest: [Int] = []) -> GameWeek {
        GameWeek(
            weekNumber: index + 1,
            startDate: day(0, weeks: index),
            endDate: day(6, weeks: index),
            sessions: sessions,
            restDays: rest.map { day($0, weeks: index) }
        )
    }

    // MARK: XP

    @Test("A completed planned session earns 10 XP per planned 5 minutes")
    func baseXP() {
        let run = session(0, minutes: 35)
        let award = engine.award(for: run, in: week(0, [run]))
        #expect(award.total == 70)
        #expect(award.lines.first?.reason == .plannedSession(minutes: 35))
    }

    @Test("Extra training the athlete adds earns no XP")
    func unplannedEarnsNothing() {
        let extra = session(1, minutes: 90, prescribed: false, rpe: 6)
        #expect(engine.award(for: extra, in: week(0, [extra])).isEmpty)
        #expect(engine.preview(for: extra, in: week(0, [extra])) == nil)
    }

    @Test("Going harder than prescribed never adds a bonus")
    func effortAboveTargetEarnsNoBonus() {
        let easy = RPERange(3, 4)
        let onTarget = session(0, minutes: 30, target: easy, rpe: 4)
        let tooHard = session(2, minutes: 30, target: easy, rpe: 7)
        let plan = week(0, [onTarget, tooHard])

        #expect(engine.award(for: onTarget, in: plan).lines.contains { $0.reason == .effortOnTarget })
        #expect(!engine.award(for: tooHard, in: plan).lines.contains { $0.reason == .effortOnTarget })
    }

    @Test("The longest session is the key session and earns 1.5×")
    func keySession() {
        let short = session(0, minutes: 30)
        let long = session(3, minutes: 60)
        let plan = week(0, [short, long])

        #expect(engine.keySessionID(in: plan) == long.id)
        #expect(engine.award(for: long, in: plan).total == 180)
        #expect(engine.preview(for: long, in: plan)?.isKeySession == true)
    }

    @Test("A brick is the key session even when a run is longer")
    func multisportIsKey() {
        let run = session(0, minutes: 70)
        let brick = session(5, minutes: 50, multisport: true)
        #expect(engine.keySessionID(in: week(0, [run, brick])) == brick.id)
    }

    @Test("Session XP is capped")
    func sessionCap() {
        let long = session(0, minutes: 300)
        #expect(engine.award(for: long, in: week(0, [long])).total == GameRules().maximumSessionXP)
    }

    @Test("Reporting effort and checking in add XP")
    func reportAndCheckIn() {
        let run = session(0, minutes: 30, rpe: 5, checkIn: true)
        let award = engine.award(for: run, in: week(0, [run]))
        #expect(award.total == 60 + 15 + 10)
    }

    @Test("A kept rest day earns XP, one with extra training does not")
    func restDays() {
        let plan = week(0, [
            session(0),
            session(2, minutes: 60, prescribed: false)
        ], rest: [1, 2])
        let kept = engine.restDaysKept(in: plan, asOf: day(5))
        #expect(kept == [day(1)])
    }

    @Test("Building a plan earns the Session 0 bonus")
    func planBuiltBonus() {
        let state = engine.state(weeks: [week(0, [session(3, status: .planned)])], hasPlan: true, asOf: day(0))
        #expect(state.totalXP == GameRules().planBuiltXP)
        #expect(state.level.level == 1)
    }

    // MARK: Levels

    @Test("Levels need 150 + 50n XP each and stop at 30")
    func levels() {
        #expect(engine.level(forXP: 0) == GameLevel(level: 1, xpIntoLevel: 0, xpForNextLevel: 200))
        #expect(engine.level(forXP: 199).level == 1)
        #expect(engine.level(forXP: 200) == GameLevel(level: 2, xpIntoLevel: 0, xpForNextLevel: 250))
        #expect(engine.level(forXP: 1_000_000).level == 30)
        #expect(engine.level(forXP: 1_000_000).isMaximum)
        #expect(GameRank(level: 7) == .regular)
    }

    // MARK: Weeks and streaks

    @Test("A week clears at 75% of planned workouts including the key session")
    func weekCleared() {
        let key = session(5, minutes: 90)
        let cleared = week(0, [session(0), session(2), session(3, status: .skipped), key])
        let missingKey = week(0, [session(0), session(2), session(3), session(5, minutes: 90, status: .skipped)])

        #expect(engine.isCleared(cleared))
        #expect(!engine.isCleared(missingKey))
    }

    @Test("Cleared weeks build a streak and earn a shield every three weeks")
    func streakAndShields() {
        let weeks = (0..<3).map { week($0, [session(0, weeks: $0), session(3, weeks: $0)]) }
        let result = engine.streak(for: weeks, asOf: day(0, weeks: 3))
        #expect(result.weeks == 3)
        #expect(result.shields == 1)
    }

    @Test("A shield covers one missed week")
    func shieldCoversMiss() {
        var weeks = (0..<3).map { week($0, [session(0, weeks: $0), session(3, weeks: $0)]) }
        weeks.append(week(3, [session(0, weeks: 3, status: .skipped), session(3, weeks: 3, status: .skipped)]))
        let result = engine.streak(for: weeks, asOf: day(0, weeks: 4))
        #expect(result.weeks == 3)
        #expect(result.shields == 0)
    }

    @Test("A missed week without a shield resets the streak")
    func missResets() {
        let weeks = [
            week(0, [session(0), session(3)]),
            week(1, [session(0, weeks: 1, status: .skipped), session(3, weeks: 1, status: .skipped)])
        ]
        #expect(engine.streak(for: weeks, asOf: day(0, weeks: 2)).weeks == 0)
    }

    @Test("A week with significant pain pauses the streak instead of breaking it")
    func painPauses() {
        let weeks = [
            week(0, [session(0), session(3)]),
            week(1, [session(0, weeks: 1, pain: true), session(3, weeks: 1, status: .skipped)]),
            week(2, [session(0, weeks: 2), session(3, weeks: 2)])
        ]
        #expect(engine.streak(for: weeks, asOf: day(0, weeks: 3)).weeks == 2)
    }

    @Test("The current week does not count toward the streak until it ends")
    func currentWeekPending() {
        let weeks = [week(0, [session(0), session(1)])]
        #expect(engine.streak(for: weeks, asOf: day(3)).weeks == 0)
    }

    @Test("Week stars reward showing up, keeping the effort and resting")
    func stars() {
        let steady = RPERange(4, 6)
        let plan = week(0, [
            session(0, target: steady, rpe: 5),
            session(2, target: steady, rpe: 6),
            session(4, target: steady, rpe: 5)
        ], rest: [1, 3])

        let stars = engine.stars(for: plan, asOf: day(0, weeks: 1))
        #expect(stars == GameWeekStars(showedUp: true, keptEffort: true, recovered: true))
        #expect(stars.count == 3)
    }

    @Test("The day strip marks done, rest kept, today and planned days")
    func dayStrip() {
        let plan = week(0, [
            session(0),
            session(2, status: .planned),
            session(4, status: .planned)
        ], rest: [1, 5])

        let states = engine.days(for: plan, asOf: day(2)).map(\.state)
        #expect(states == [.done, .restKept, .today, .empty, .planned, .rest, .empty])
    }

    // MARK: Milestones

    @Test("The next milestone is the closest unreached rung")
    func nextMilestone() {
        let next = GameMilestoneFinder.next(
            bestMeters: [.swimming: 200, .running: 3_000],
            achieved: [.swim100Continuous]
        )
        #expect(next?.kind == .swim250Continuous)
        #expect(next?.fraction == 0.8)
    }

    @Test("No milestone is suggested for a sport with no evidence")
    func noEvidenceNoMilestone() {
        #expect(GameMilestoneFinder.next(bestMeters: [:], achieved: []) == nil)
    }
}
