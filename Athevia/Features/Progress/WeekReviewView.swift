import SwiftData
import SwiftUI

/// The §18 week review: what happened per sport, and what follows from it.
struct WeekReviewView: View {
    let plan: WeeklyPlan

    @Query private var plans: [WeeklyPlan]

    private var analysis: WeeklyAnalysis {
        WeeklyAnalyser().analyse(plan)
    }

    private var nextWeekExists: Bool {
        plans.contains { $0.weekNumber == plan.weekNumber + 1 }
    }

    /// The week takes its most cautious sport, matching how the engine decides.
    private var overallStatus: AssessmentStatus {
        analysis.sports.map(\.status).max { $0.caution < $1.caution } ?? .maintain
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text(TrainingFormatter.weekRange(start: analysis.startDate, end: analysis.endDate))
                    .font(.subheadline)
                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))

                banner
                gameStars

                ForEach(analysis.sports) { sport in
                    sportCard(sport)
                }

                if analysis.sports.isEmpty {
                    Text("No sessions have been reported for this week yet.")
                        .font(.subheadline)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                }

                if !nextWeekExists {
                    NavigationLink {
                        NextWeekPreviewView(previousWeek: plan)
                    } label: {
                        Text("Preview Week \(plan.weekNumber + 1)")
                    }
                    .buttonStyle(PrimaryActionButtonStyle())
                    .disabled(!analysis.isReadyForNextWeek)

                    if !analysis.isReadyForNextWeek {
                        Text("Available once every completed session this week has a report.")
                            .font(.footnote)
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .atheviaScreen()
        .navigationTitle("Week \(analysis.weekNumber) Analysis")
        .navigationBarTitleDisplayMode(.large)
    }

    private var gameStars: some View {
        let engine = GameEngine()
        let week = GameWeek(plan: plan)
        let stars = engine.stars(for: week)
        let state = engine.state(weeks: GameStateBuilder.weeks(from: plans), hasPlan: true)
        let prescribed = week.sessions.filter(\.isPrescribed)
        let completed = prescribed.filter { $0.status == .completed }
        let reported = completed.filter { $0.targetRPE != nil && $0.reportedRPE != nil }
        let onTarget = reported.filter(engine.effortOnTarget).count
        let today = Calendar.current.startOfDay(for: .now)
        let pastRest = week.restDays.filter { Calendar.current.startOfDay(for: $0) < today }.count
        let keptRest = engine.restDaysKept(in: week).count

        let keyDone = engine.keySessionID(in: week).map { key in completed.contains { $0.id == key } }
        let showedUp = "\(completed.count) of \(prescribed.count)" + (keyDone == true ? " · key session done" : "")
        let effort = reported.isEmpty ? "Report effort to earn it" : "\(onTarget) of \(reported.count) on target"
        let rest = pastRest == 0 ? "No rest days yet" : "\(keptRest) of \(pastRest) rest days kept"

        return GameWeekStarsCard(
            stars: stars,
            showedUpDetail: showedUp,
            effortDetail: effort,
            restDetail: rest,
            streakWeeks: state.streakWeeks,
            shields: state.shields
        )
    }

    private var banner: some View {
        HStack(spacing: 8) {
            Image(systemName: overallStatus == .progress ? "checkmark.circle.fill" : "info.circle.fill")
                .font(.footnote)
            Text(overallStatus.weekHeadline)
                .font(.subheadline.weight(.medium))
            Spacer(minLength: 0)
            Text("\(analysis.completedSessions)/\(analysis.plannedSessions)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
        }
        .padding(12)
        .background(overallStatus.tint.opacity(0.14), in: .rect(cornerRadius: 12))
        .foregroundStyle(overallStatus.tint)
    }

    private func sportCard(_ sport: SportAnalysis) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: sport.sport.discipline.symbolName)
                        .font(.footnote)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    Text(sport.sport.displayName)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    StatusPill(status: sport.status)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), alignment: .leading)], alignment: .leading, spacing: 12) {
                    StatTile(value: "\(sport.completedSessions) / \(sport.plannedSessions)", label: "Sessions")
                    StatTile(value: volume(for: sport), label: sport.sport == .swimming ? "Distance" : "Duration")
                    StatTile(
                        value: sport.averageRPE.map { $0.formatted(.number.precision(.fractionLength(0...1))) } ?? "Not reported",
                        label: "Avg effort"
                    )
                    StatTile(value: DecisionExplanation.painValue(for: sport), label: "Pain")
                }

                Divider()

                Text(DecisionExplanation.change(for: sport, parameters: plan.parameters))
                    .font(.subheadline)

                ForEach(Array(sport.reasons.filter(\.isSafetyCritical).enumerated()), id: \.offset) { _, reason in
                    Text(reason.summary)
                        .font(.footnote)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                }

                WhyButton(explanation: .weekly(sport, parameters: plan.parameters))
            }
        }
    }

    private func volume(for sport: SportAnalysis) -> String {
        if sport.sport == .swimming {
            return sport.totalDistanceMeters > 0
                ? TrainingFormatter.distance(meters: sport.totalDistanceMeters)
                : "—"
        }
        return sport.totalDurationSeconds > 0
            ? TrainingFormatter.totalDuration(seconds: sport.totalDurationSeconds)
            : "—"
    }
}

