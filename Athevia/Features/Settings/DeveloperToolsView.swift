#if DEBUG
import SwiftData
import SwiftUI

/// §32 developer tools: exercise the full loop without performing a workout.
///
/// Writes ordinary feedback through the same model methods the UI uses, so what
/// the engine sees here is identical to a real report.
struct DeveloperToolsView: View {
    @AppStorage(AtheviaTheme.preferenceKey) private var gamingThemeEnabled = false
    @AppStorage(GamingPalette.preferenceKey) private var gamingPalette = GamingPalette.defaultPalette.rawValue
    @AppStorage(GameLayerMode.preferenceKey) private var gameLayerMode = GameLayerMode.default.rawValue

    @Environment(\.modelContext) private var modelContext
    @Environment(\.healthProvider) private var health
    @Query(sort: \WeeklyPlan.startDate, order: .reverse) private var plans: [WeeklyPlan]
    @Query private var profiles: [AthleteProfile]

    @State private var message: String?
    @State private var source = HealthProviderResolver.selected
    @State private var dataset = SimulationSettings.dataset

    /// Chooses what the app reads health data from.
    ///
    /// The provider is resolved once at launch, so a change here needs a
    /// relaunch to take effect — saying so is better than appearing to switch
    /// and leaving half the app on the old data.
    @ViewBuilder
    private var healthSourceSection: some View {
        Section {
            Picker("Source", selection: $source) {
                ForEach(HealthDataSource.allCases, id: \.self) { option in
                    Text(option.displayName).tag(option)
                }
            }
            .onChange(of: source) { _, newValue in
                HealthProviderResolver.selected = newValue
                message = "Source set to \(newValue.displayName). Relaunch to apply."
            }

            if source == .simulated {
                Picker("Dataset", selection: $dataset) {
                    ForEach(SimulationDataset.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .onChange(of: dataset) { _, newValue in
                    SimulationSettings.dataset = newValue
                    message = "Dataset set to \(newValue.displayName). Relaunch to apply."
                }

                Text(dataset.detail)
                    .font(.caption)
                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))

                if dataset.scenarioSetup() != nil {
                    Button("Apply scenario profile") {
                        applyScenarioProfile()
                    }
                }
            }
        } header: {
            Text("Health data source")
        } footer: {
            Text("Simulated data is Debug-only, never written back to Health, and never used by a release build. Relaunch after changing.")
        }

        Section {
            NavigationLink("Browse workout history") {
                WorkoutHistoryView()
            }

            NavigationLink("Shadow evaluation") {
                ShadowEvaluationView()
            }
        } footer: {
            Text("Everything in Health, including activities Athevia does not train. Read-only, with load, intensity and sport balance computed from the workouts you filter to.\n\nShadow evaluation compares the training engine's decision with what the intelligence signals suggest. It never changes your plan.")
        }
    }

    private struct Scenario: Identifiable {
        let id = UUID()
        let name: String
        let detail: String
        let draft: FeedbackDraft
    }

    private let scenarios: [Scenario] = [
        Scenario(
            name: "Easy week",
            detail: "RPE 3, no pain, good recovery — expect every sport to progress",
            draft: FeedbackDraft(rpe: 3, painScore: 0, recoveryFeeling: .good)
        ),
        Scenario(
            name: "Hard week",
            detail: "RPE 7, pain 1 — expect maintain",
            draft: FeedbackDraft(rpe: 7, painScore: 1, recoveryFeeling: .okay)
        ),
        Scenario(
            name: "Painful week",
            detail: "RPE 8, pain 5 — expect reduce",
            draft: FeedbackDraft(rpe: 8, painScore: 5, painLocations: [.shin], recoveryFeeling: .tired)
        ),
        Scenario(
            name: "Warning symptom",
            detail: "Dizziness reported — expect recovery required",
            draft: FeedbackDraft(rpe: 3, painScore: 0, symptoms: [.dizziness])
        )
    ]

    private var appearanceSection: some View {
        Section {
            Toggle(isOn: $gamingThemeEnabled) {
                Label("Gaming theme", systemImage: "gamecontroller")
            }
            .accessibilityIdentifier("settings.gamingTheme")
            .accessibilityHint("Changes appearance only. Your training and workouts stay the same.")
            if gamingThemeEnabled {
                NavigationLink {
                    ThemeColorsView()
                } label: {
                    HStack {
                        Label("Theme colours", systemImage: "paintpalette")
                        Spacer()
                        Text(GamingPalette.resolve(gamingPalette).name)
                            .font(.subheadline)
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                }
                .accessibilityIdentifier("settings.themeColors")
            }
            Picker(selection: $gameLayerMode) {
                ForEach(GameLayerMode.allCases) { mode in
                    Text(mode.displayName).tag(mode.rawValue)
                }
            } label: {
                Label("Game layer", systemImage: "star.circle")
            }
            .accessibilityIdentifier("settings.gameLayer")
        } header: {
            Text("Appearance")
        } footer: {
            Text((gamingThemeEnabled ? "Gaming appearance. " : "Classic appearance. ") + "Game layer: " + GameLayerMode.resolve(gameLayerMode).summary)
                .accessibilityIdentifier("settings.themeDescription")
        }
    }

    var body: some View {
        List {
            Group {
            appearanceSection
            healthSourceSection

            if let plan = simulationPlan {
                Section {
                    ForEach(scenarios) { scenario in
                        Button {
                            complete(plan, with: scenario.draft)
                            message = "\(scenario.name) applied to week \(plan.weekNumber)."
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(scenario.name)
                                Text(scenario.detail)
                                    .font(.caption)
                                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                            }
                        }
                    }
                } header: {
                    Text("Report week \(plan.weekNumber)")
                } footer: {
                    Text("Fills every training session with the same report, then creates the next week automatically.")
                }

                Section {
                    Button("Create multisport test workout for today") {
                        createMultisportTestWorkoutToday(in: plan)
                    }
                } header: {
                    Text("Multisport execution")
                } footer: {
                    Text("Debug-only. Replaces today's unrecorded generated placeholder with the production Bike + Run Brick so phone execution can be tested immediately.")
                }

                Section("Recovery check-ins") {
                    Button("Add good check-ins") {
                        checkIn(plan, pain: 0, soreness: .none, energy: .good)
                        message = "Good check-ins added."
                    }
                    Button("Add sore check-ins") {
                        checkIn(plan, pain: 0, soreness: .moderate, energy: .low)
                        message = "Sore check-ins added — progression should be held."
                    }
                }

                Section {
                    if source == .simulated {
                        Button("Attach simulated Health workouts") {
                            Task { await attachFromProvider(plan) }
                        }
                    } else {
                        Text("Switch Source to Simulated Data above to attach fixture workouts.")
                            .font(.footnote)
                            .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                    }
                } footer: {
                    // Fabricated summaries carry a random UUID that HealthKit
                    // cannot resolve, so no samples come back and the charts
                    // stay empty. Provider workouts keep their fixture id.
                    Text("Takes workouts from the chosen dataset, so heart-rate charts, zones, intensity and load all render through the production path.")
                }

                Section {
                    Button("Strip evidence from week \(plan.weekNumber)") {
                        stripEvidence(plan)
                        message = "Reports and recorded data removed."
                    }
                } footer: {
                    Text("Leaves the sessions in place with no report and no Health data, so the unmeasured case can be checked.")
                }

                Section {
                    Button("Attach recorded data — as prescribed") {
                        attachRecorded(plan, factor: 0.97)
                        message = "Recorded data attached at full completion."
                    }
                    Button("Attach recorded data — half completed") {
                        attachRecorded(plan, factor: 0.5)
                        message = "Recorded data attached at 50%. Expect reduce."
                    }
                    Button("Attach recorded data + GPS route") {
                        attachRecorded(plan, factor: 0.97, includesRoute: true)
                        message = "Recorded data with a simulated GPS route attached."
                    }
                } header: {
                    Text("Simulated Apple Health")
                } footer: {
                    Text("Stands in for an import so Workout Detail shows a Recorded section. Uses Athevia's own model, not HealthKit.")
                }

                Section {
                    Button("Clear all reports", role: .destructive) {
                        for workout in plan.trainingSessions {
                            workout.clearCompletion()
                        }
                        try? modelContext.save()
                        message = "Reports cleared."
                    }
                }
            } else {
                Text("No plan available.")
                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
            }

            Section {
                Button("Start over — reset Athevia", role: .destructive) {
                    Task { await startOver() }
                }

                Button("Reset seed data", role: .destructive) {
                    Task { await resetSeedData() }
                }
            } footer: {
                Text("Start Over clears Athevia's local profile and training data. Apple Health is not deleted; workouts from before the reset are ignored when the fresh plan imports. Resetting reinstalls the fixed week one without touching setup.")
            }
            }
            .atheviaListRow()
        }
        .atheviaList()
        .atheviaScreen()
        .navigationTitle("Developer")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Developer", isPresented: showingMessage) {
            Button("OK", role: .cancel) { message = nil }
        } message: {
            Text(message ?? "")
        }
    }


    private func createMultisportTestWorkoutToday(in plan: WeeklyPlan) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        let todaysWorkouts = plan.orderedWorkouts.filter {
            calendar.isDate($0.date, inSameDayAs: today)
        }

        let immutableToday = todaysWorkouts.filter {
            $0.isCompleted || $0.hasReport || $0.importedSummary != nil || $0.isSkipped
        }
        guard immutableToday.isEmpty else {
            message = "Today's existing workout has recorded history. Reset seed data first so the smoke test cannot overwrite it."
            return
        }

        for workout in todaysWorkouts where workout.origin == .generated {
            plan.workouts.removeAll { $0.id == workout.id }
            modelContext.delete(workout)
        }

        let prescription = MultisportTrainingPolicy().brick(parameters: plan.parameters)
        let brick = MultisportPrescribedSessions.brick(
            on: today,
            parameters: plan.parameters,
            prescription: prescription
        )
        plan.workouts.append(brick)
        modelContext.insert(brick)

        do {
            try modelContext.save()
            message = "Bike + Run Brick created for today. Open Today and tap Start Workout."
        } catch {
            message = "Could not create multisport test workout: \(error.localizedDescription)"
        }
    }


    private func applyScenarioProfile() {
        guard let scenario = dataset.scenarioSetup(),
              let profile = profiles.first else {
            message = "This dataset does not define a profile scenario."
            return
        }

        profile.setup = scenario
        if dataset == .poolMismatchBeginner {
            profile.poolLengthMeters = 50
        }

        if dataset == .sprintTriRecoveryProblem,
           let workout = simulationPlan?.trainingSessions.first {
            workout.recordCompletion(
                with: FeedbackDraft(
                    rpe: 7,
                    painScore: 6,
                    recoveryFeeling: .tired
                )
            )
        }

        do {
            try modelContext.save()
            if let plan = simulationPlan {
                _ = try PlanStore(context: modelContext).reassess(
                    plan,
                    poolLengthMeters: profile.poolLengthMeters
                )
            }
            message = "Applied \(dataset.displayName). Attach simulated Health workouts to populate its recorded evidence."
        } catch {
            message = "Could not apply scenario: \(error.localizedDescription)"
        }
    }


    private func startOver() async {
        await clearExternalTrainingState()
        SeedDataInstaller.eraseAll(in: modelContext)
        message = "Athevia data erased. Relaunch to go through setup."
    }

    private func resetSeedData() async {
        await clearExternalTrainingState()
        SeedDataInstaller.reset(in: modelContext)

        let freshPlans = (try? modelContext.fetch(
            FetchDescriptor<WeeklyPlan>(sortBy: [SortDescriptor(\.startDate)])
        )) ?? []
        let freshPlan = freshPlans.currentPlan()

        _ = WatchAppPlanSync.sync(freshPlan)
        await WatchScheduleSync.sync(freshPlan)
        await TrainingNotificationManager.shared.synchronize(plans: freshPlans)

        message = "Seed reinstalled and synced as the only active training week."
    }

    private func clearExternalTrainingState() async {
        await TrainingNotificationManager.shared.removeAllOwnedPendingRequests()
        _ = WatchAppPlanSync.sync(nil)

        let scheduler = WorkoutKitScheduler()
        if scheduler.isSupported {
            await scheduler.removeAllScheduled()
        }
    }

    private var showingMessage: Binding<Bool> {
        Binding(get: { message != nil }, set: { if !$0 { message = nil } })
    }

    /// Calendar selection stays on the real current week; simulation instead
    /// advances through the first plan that has not already been completed.
    private var simulationPlan: WeeklyPlan? {
        plans
            .filter { $0.status != .completed }
            .min { $0.weekNumber < $1.weekNumber }
    }

    private func complete(_ plan: WeeklyPlan, with draft: FeedbackDraft) {
        for workout in plan.trainingSessions {
            workout.recordCompletion(with: draft)
        }
        try? modelContext.save()
        _ = try? PlanStore(context: modelContext).generateNextWeekIfReady(after: plan)
    }

    /// Attaches workouts from whichever provider is selected.
    ///
    /// Matched by sport rather than by date: a fixture's days rarely coincide
    /// with the plan's, and the point is to populate the week rather than to
    /// exercise the matcher.
    private func attachFromProvider(_ plan: WeeklyPlan) async {
        let end = Date.now
        guard let start = Calendar.current.date(byAdding: .day, value: -120, to: end),
              let workouts = try? await health.workouts(from: start, to: end) else {
            message = "Could not read workouts from the selected source."
            return
        }

        let known = Set(
            (try? modelContext.fetch(FetchDescriptor<ImportedWorkoutSummary>()))?.map(\.healthKitUUID) ?? []
        )
        var available = workouts.filter { !known.contains($0.healthKitUUID) }

        var attached = 0
        for session in plan.trainingSessions where session.importedSummary == nil {
            guard let sport = session.discipline.sport,
                  let index = available.firstIndex(where: { $0.sport == sport }) else { continue }

            let summary = ImportedWorkoutSummary(available.remove(at: index))
            modelContext.insert(summary)
            session.attach(summary)
            attached += 1
        }

        guard attached > 0 else {
            message = "No unused workouts matched this week's sports."
            return
        }

        try? modelContext.save()
        message = "Attached \(attached) workout\(attached == 1 ? "" : "s") with full sample data."
    }

    /// Removes every trace of what happened, leaving sessions that took place
    /// with nothing measuring them — the one case real data rarely produces.
    private func stripEvidence(_ plan: WeeklyPlan) {
        for workout in plan.trainingSessions {
            if let feedback = workout.feedback {
                modelContext.delete(feedback)
                workout.feedback = nil
            }
            if let summary = workout.importedSummary {
                modelContext.delete(summary)
                workout.importedSummary = nil
            }
        }
        try? modelContext.save()
    }

    private func checkIn(_ plan: WeeklyPlan, pain: Int, soreness: SorenessLevel, energy: EnergyLevel) {        for workout in plan.trainingSessions where workout.hasReport {
            workout.recordRecoveryCheckIn(painScore: pain, soreness: soreness, energy: energy)
        }
        try? modelContext.save()
    }

    /// Plausible per-sport metrics. Every sport records heart rate, including
    /// pool swims; only ascent is genuinely absent indoors.
    private func attachRecorded(_ plan: WeeklyPlan, factor: Double, includesRoute: Bool = false) {
        for workout in plan.trainingSessions {
            guard let sport = workout.discipline.sport else { continue }

            let start = Calendar.current.date(bySettingHour: 7, minute: 12, second: 0, of: workout.date) ?? workout.date
            let duration = (workout.estimatedDurationSeconds ?? 1800) * factor
            let distanceOverride = workout.estimatedDistanceMeters.map { $0 * factor }
            let heartRate = averageHeartRate(for: sport)
            let distance = (distanceOverride ?? estimatedDistance(for: sport, seconds: duration))
            let lengths = sport == .swimming ? Int((distance ?? 0) / 25) : nil

            let summary = ImportedWorkoutSummary(
                healthKitUUID: UUID(),
                sport: sport,
                startDate: start,
                endDate: start.addingTimeInterval(duration),
                duration: duration,
                distanceMeters: distance,
                averageHeartRate: heartRate,
                maximumHeartRate: heartRate + 26,
                elevationAscendedMeters: sport == .cycling ? 85 : nil,
                swimmingLengths: lengths,
                swimmingStrokeCount: lengths.map { Double($0) * 19 },
                // Two lengths without stopping, which is the beginner reality.
                longestContinuousSwimMeters: lengths.map { _ in 50 },
                metrics: RecordedMetrics(
                    averageCadence: sport == .running ? 162 : nil,
                    route: includesRoute && sport != .swimming
                        ? simulatedRoute(startingAt: start, duration: duration)
                        : []
                ),
                source: "com.apple.workout"
            )

            modelContext.insert(summary)
            workout.attach(summary)
        }
        try? modelContext.save()
    }

    /// Deterministic loop-shaped route for exercising route UI without Location Services.
    /// Debug-only and stored through the same RecordedMetrics path as real phone GPS.
    private func simulatedRoute(startingAt start: Date, duration: TimeInterval) -> [RecordedRoutePoint] {
        let centerLatitude = 17.4435
        let centerLongitude = 78.3772
        let pointCount = 36

        return (0..<pointCount).map { index in
            let progress = Double(index) / Double(pointCount - 1)
            let angle = progress * Double.pi * 2
            let latitude = centerLatitude + sin(angle) * 0.006 + sin(angle * 2) * 0.0015
            let longitude = centerLongitude + cos(angle) * 0.007

            return RecordedRoutePoint(
                latitude: latitude,
                longitude: longitude,
                altitudeMeters: 540 + sin(angle * 3) * 8,
                timestamp: start.addingTimeInterval(duration * progress)
            )
        }
    }

    private func averageHeartRate(for sport: Sport) -> Double {
        switch sport {
        case .running: 142
        case .swimming: 131
        case .cycling: 128
        }
    }

    private func estimatedDistance(for sport: Sport, seconds: TimeInterval) -> Double? {
        switch sport {
        case .running: seconds * 2.2      // ~7:35 / km
        case .cycling: seconds * 5.0      // ~18 km/h
        case .swimming: nil
        }
    }
}

private struct ThemeColorsView: View {
    @Environment(\.atheviaTheme) private var theme
    @AppStorage(GamingPalette.preferenceKey) private var gamingPalette = GamingPalette.defaultPalette.rawValue

    var body: some View {
        List {
            Section {
                palettePreview
            }
            .atheviaListRow()
            Section {
                ForEach(GamingPalette.allCases) { palette in
                    paletteOption(palette)
                }
            } header: {
                Text("Colour palettes")
            } footer: {
                Text("Colours apply immediately across the app.")
            }
            .atheviaListRow()
        }
        .atheviaList()
        .navigationTitle("Theme colours")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func paletteOption(_ palette: GamingPalette) -> some View {
        let selected = GamingPalette.resolve(gamingPalette) == palette
        return Button {
            gamingPalette = palette.rawValue
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(palette.name)
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(theme.color(.accent, classic: .primary))
                }
                HStack(spacing: 8) {
                    ForEach([GamingPalette.Role.surface, .hero, .accent, .highlight], id: \.self) { role in
                        Circle()
                            .fill(palette.color(role))
                            .frame(width: 22, height: 22)
                            .overlay(Circle().strokeBorder(.white.opacity(0.4), lineWidth: 1))
                    }
                    Text(palette.summary)
                        .font(.caption)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                }
            }
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(palette.name)
        .accessibilityValue(selected ? "Selected" : "Not selected")
        .accessibilityHint(palette.summary + ". Applies immediately.")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("settings.palette.\(palette.rawValue)")
    }

    private var palettePreview: some View {
        let palette = GamingPalette.resolve(gamingPalette)
        return VStack(alignment: .leading, spacing: 12) {
            Label("Theme preview", systemImage: "sparkles")
                .font(.caption.weight(.semibold))
                .foregroundStyle(palette.color(.highlight))
            Text("Ready for your next workout?")
                .font(.headline)
                .foregroundStyle(palette.color(.text))
            Button("Start workout") { }
                .buttonStyle(PrimaryActionButtonStyle())
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            Text("Sample button · Preview only")
                .font(.caption)
                .foregroundStyle(palette.color(.secondaryText))
        }
        .padding(16)
        .background(palette.heroGradient, in: RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("settings.palettePreview")
    }

}

#endif

