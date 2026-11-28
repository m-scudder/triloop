import SwiftUI

struct StartingPointStepView: View {
    @Environment(\.atheviaTheme) private var theme

    @Bindable var model: OnboardingModel
    @State private var poolText = ""
    @State private var customPoolSelected = false
    @FocusState private var isEditingPool: Bool

    private let compactColumns = [
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    var body: some View {
        OnboardingStep(isPrimaryEnabled: model.canAdvance, primary: model.advance) {
            OnboardingHeader(title: "Where are you starting?")

            athleteStats

            VStack(spacing: 12) {
                ForEach([Sport.running, .cycling, .swimming], id: \.self) { sport in
                    sportCard(sport)
                }
            }

            if model.selectedSports.isEmpty {
                Label("Select at least one sport.", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
            } else if model.isSportSelected(.swimming),
                      !PoolLength.isValid(model.poolLengthMeters) {
                Label("Choose a valid pool length.", systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(AtheviaAdaptiveStyle(.orange, gaming: .warning))
            }
        }
        .toolbar {
            if isEditingPool {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button {
                        isEditingPool = false
                    } label: {
                        Image(systemName: "checkmark")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Done")
                }
            }
        }
    }

    @ViewBuilder
    private func sportCard(_ sport: Sport) -> some View {
        let selected = model.isSportSelected(sport)

        VStack(alignment: .leading, spacing: 0) {
            Button {
                model.toggleSport(sport)
                if !selected && sport == .swimming {
                    preparePoolState()
                }
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(
                            selected
                                ? AnyShapeStyle(sport.discipline.themedTint(theme))
                                : AnyShapeStyle(.secondary)
                        )

                    DisciplineBadge(discipline: sport.discipline, size: 38)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(sport.displayName)
                            .font(.headline)
                            .foregroundStyle(.primary)

                        if selected {
                            Text(summary(sport))
                                .font(.subheadline)
                                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                                .lineLimit(2)
                        }
                    }

                    Spacer(minLength: 8)
                }
                .padding(14)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("startingPoint.\(sport.rawValue)")
            .accessibilityLabel("\(sport.displayName), \(selected ? "selected" : "not selected")")
            .accessibilityAddTraits(selected ? [.isSelected] : [])

            if selected {
                Divider()
                    .padding(.horizontal, 14)

                VStack(alignment: .leading, spacing: 12) {
                    SectionEyebrow(text: abilityTitle(for: sport))
                    baselineChoices(sport)

                    SectionEyebrow(text: "Plan workouts by")
                    HStack(spacing: 8) {
                        ForEach(WorkoutPrescriptionBasis.allCases, id: \.self) { basis in
                            AtheviaChoiceChip(
                                title: basis.displayName,
                                isSelected: model.prescriptionBasis(for: sport) == basis,
                                tint: sport.discipline.themedTint(theme)
                            ) {
                                model.choose(prescriptionBasis: basis, for: sport)
                            }
                        }
                    }

                    if sport == .swimming {
                        swimmingDetails
                    }
                }
                .padding(14)
            }
        }
        .background(AtheviaAdaptiveStyle(.background.secondary, gaming: .surface), in: .rect(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    selected ? sport.discipline.themedTint(theme).opacity(0.75) : Color.secondary.opacity(0.18),
                    lineWidth: selected ? 1.5 : 0.5
                )
        )
    }

    private func abilityTitle(for sport: Sport) -> String {
        switch sport {
        case .running: "Running now"
        case .swimming: "Longest continuous swim"
        case .cycling: "Comfortable ride"
        }
    }

    @ViewBuilder
    private func baselineChoices(_ sport: Sport) -> some View {
        LazyVGrid(columns: compactColumns, spacing: 8) {
            switch sport {
            case .running:
                ForEach(RunningBaseline.allCases, id: \.self) { baseline in
                    AtheviaChoiceChip(
                        title: shortLabel(baseline),
                        isSelected: model.setup.baseline.running == baseline,
                        tint: sport.discipline.themedTint(theme)
                    ) {
                        model.choose(running: baseline)
                    }
                }

            case .swimming:
                ForEach(SwimmingBaseline.allCases, id: \.self) { baseline in
                    AtheviaChoiceChip(
                        title: baseline.displayName,
                        isSelected: model.setup.baseline.swimming == baseline,
                        tint: sport.discipline.themedTint(theme)
                    ) {
                        model.choose(swimming: baseline)
                    }
                }

            case .cycling:
                ForEach(CyclingBaseline.allCases, id: \.self) { baseline in
                    AtheviaChoiceChip(
                        title: shortLabel(baseline),
                        isSelected: model.setup.baseline.cycling == baseline,
                        tint: sport.discipline.themedTint(theme)
                    ) {
                        model.choose(cycling: baseline)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var swimmingDetails: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionEyebrow(text: "Stroke")

            HStack(spacing: 8) {
                ForEach(SwimStroke.allCases, id: \.self) { stroke in
                    AtheviaChoiceChip(
                        title: stroke.displayName,
                        isSelected: model.setup.baseline.stroke == stroke,
                        tint: Discipline.swimming.tint
                    ) {
                        model.choose(stroke: stroke)
                    }
                }
            }

            SectionEyebrow(text: "Pool length")

            HStack(spacing: 8) {
                poolChoice("25 m", meters: 25)
                poolChoice("50 m", meters: 50)

                AtheviaChoiceChip(
                    title: "Other",
                    isSelected: customPoolSelected,
                    tint: Discipline.swimming.tint
                ) {
                    customPoolSelected = true
                    poolText = ""
                    model.setPoolLength(0)
                    isEditingPool = true
                }
            }

            if customPoolSelected {
                TextField("Pool length in metres", text: $poolText)
                    .keyboardType(.numberPad)
                    .submitLabel(.done)
                    .textFieldStyle(.roundedBorder)
                    .focused($isEditingPool)
                    .onSubmit { isEditingPool = false }
                    .onChange(of: poolText) { _, value in
                        let metres = (try? Double(value, format: .number)) ?? 0
                        model.setPoolLength(PoolLength.isValid(metres) ? metres : 0)
                    }
            }
        }
    }

    private func poolChoice(_ title: String, meters: Double) -> some View {
        AtheviaChoiceChip(
            title: title,
            isSelected: !customPoolSelected && model.poolLengthMeters == meters,
            tint: Discipline.swimming.tint
        ) {
            customPoolSelected = false
            poolText = ""
            isEditingPool = false
            model.setPoolLength(meters)
        }
    }

    private func preparePoolState() {
        customPoolSelected = PoolLength.isValid(model.poolLengthMeters)
            && model.poolLengthMeters != 25
            && model.poolLengthMeters != 50
        poolText = customPoolSelected
            ? model.poolLengthMeters.formatted(.number)
            : ""
    }

    private func shortLabel(_ baseline: RunningBaseline) -> String {
        switch baseline {
        case .none: "Not running yet"
        case .runWalk: "Run / walk"
        case .continuous10Minutes: "10 min"
        case .continuous20To30Minutes: "20–30 min"
        case .regular5K: "5 km+"
        }
    }

    private func shortLabel(_ baseline: CyclingBaseline) -> String {
        switch baseline {
        case .under20: "< 20 min"
        case .twentyToThirty: "20–30 min"
        case .thirtyToFortyFive: "30–45 min"
        case .fortyFiveToSixty: "45–60 min"
        case .sixtyPlus: "60+ min"
        }
    }

    /// Starting stats that fill in as the athlete answers. Presentation only.
    private var athleteStats: some View {
        GameLayerReader { _ in
            Card(gamingRole: .hero) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        SectionEyebrow(text: theme.isGaming ? "Build your athlete" : "Your athlete")
                        Spacer()
                        Text(theme.isGaming ? "Lv 1 · Rookie" : "Level 1")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(theme.isGaming ? theme.game(.xp) : Color.secondary)
                    }
                    ForEach([Sport.running, .cycling, .swimming], id: \.self) { sport in
                        statRow(sport)
                    }
                    Text("Your stats grow from real sessions.")
                        .font(.caption)
                        .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                }
            }
        }
    }

    private func statRow(_ sport: Sport) -> some View {
        let selected = model.isSportSelected(sport)
        return HStack(spacing: 8) {
            Image(systemName: sport.discipline.symbolName)
                .font(.caption.weight(.semibold))
                .foregroundStyle(sport.discipline.themedTint(theme))
                .frame(width: 18)
            Text(sport.displayName)
                .font(.subheadline.weight(.medium))
                .frame(width: 72, alignment: .leading)
            GameProgressBar(
                fraction: selected ? statFraction(sport) : 0,
                tint: sport.discipline.themedTint(theme)
            )
            Text(selected ? statLabel(sport) : "Not set")
                .font(.caption)
                .foregroundStyle(AtheviaAdaptiveStyle(.secondary, gaming: .secondaryText))
                .frame(width: 78, alignment: .trailing)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .accessibilityElement(children: .combine)
    }

    /// Position of the chosen answer on its own scale, with a visible minimum.
    private func statFraction(_ sport: Sport) -> Double {
        func position<T: CaseIterable & Equatable>(_ value: T) -> Double {
            let all = Array(T.allCases)
            guard all.count > 1, let index = all.firstIndex(of: value) else { return 0.1 }
            return max(Double(index) / Double(all.count - 1), 0.1)
        }
        switch sport {
        case .running: return position(model.setup.baseline.running)
        case .swimming: return position(model.setup.baseline.swimming)
        case .cycling: return position(model.setup.baseline.cycling)
        }
    }

    private func statLabel(_ sport: Sport) -> String {
        switch sport {
        case .running: shortLabel(model.setup.baseline.running)
        case .swimming: model.setup.baseline.swimming.displayName
        case .cycling: shortLabel(model.setup.baseline.cycling)
        }
    }

    private func summary(_ sport: Sport) -> String {
        let basis = model.prescriptionBasis(for: sport).displayName.lowercased()
        switch sport {
        case .running:
            return "\(shortLabel(model.setup.baseline.running)) · \(basis)"
        case .swimming:
            return "\(model.setup.baseline.swimming.displayName) · \(basis)"
        case .cycling:
            return "\(shortLabel(model.setup.baseline.cycling)) · \(basis)"
        }
    }
}

