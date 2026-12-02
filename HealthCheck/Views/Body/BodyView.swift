import SwiftUI

/// L'écran Corps : la dernière pesée en une phrase et une carte héros, la
/// composition en tuiles, l'historique en graphiques, puis l'objectif.
struct BodyView: View {
    @ObservedObject var viewModel: BodyViewModel
    @State private var period: TrendPeriod = .oneYear
    @State private var errorMessage: String?
    @State private var showingDeleteGoalConfirmation = false
    @State private var showingGoalSheet = false

    /// Couleurs d'identité des deux compartiments, partagées par la barre,
    /// les tuiles et les graphiques : la graisse est orange, le maigre cyan,
    /// partout. Ce sont des identités, pas des jugements.
    static let fatColor = HCColor.Metric.orange
    static let leanColor = HCColor.Metric.cyan

    private let columns = [GridItem(.adaptive(minimum: 175, maximum: 260), spacing: HCSpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                if let latest = viewModel.latest {
                    ScreenHeader(eyebrow: "Dernière pesée · \(HCFormat.longDate(latest.day))",
                                 title: headline(latest),
                                 tint: verdictTint)
                    BodyHeroCard(latest: latest, viewModel: viewModel, tint: verdictTint)
                    composition(latest)
                    if !viewModel.snapshots.isEmpty {
                        BodyChartsSection(viewModel: viewModel, period: $period)
                    }
                    goalSection
                } else {
                    ScreenHeader(eyebrow: "Corps", title: "Aucune pesée en base.")
                    EmptyState(title: "Aucune pesée en base",
                               message: "Importez un export Santé contenant des mesures de balance connectée.",
                               systemImage: "scalemass")
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load(period: period) } }
        .onChange(of: period) { _, newPeriod in
            try? viewModel.load(period: newPeriod)
        }
        .sheet(isPresented: $showingGoalSheet) {
            WeightGoalSheet { targetWeightKg, targetDate in
                createWeightGoal(targetWeightKg: targetWeightKg, targetDate: targetDate)
            }
        }
        .alert("Erreur", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog("Supprimer cet objectif ?", isPresented: $showingDeleteGoalConfirmation,
                            titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { deleteWeightGoal() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Cette action est irréversible.")
        }
    }

    // MARK: - La phrase de l'écran

    /// « 87,4 kg, poids stable : −0,8 kg sur 30 jours. »
    private func headline(_ latest: BodySnapshot) -> String {
        let weight = latest.weight.formatted(.number.precision(.fractionLength(1))) + " kg"
        let trend = viewModel.weightTrend.map { Self.trendLabel($0.direction).lowercased() }
        let delta = viewModel.weightDelta30d.map { Self.signedKg($0) + " sur 30 jours" }
        switch (trend, delta) {
        case let (trend?, delta?): return "\(weight), \(trend) : \(delta)."
        case let (trend?, nil): return "\(weight), \(trend)."
        case let (nil, delta?): return "\(weight) : \(delta)."
        case (nil, nil): return "\(weight) à la dernière pesée."
        }
    }

    /// Sans objectif il n'y a rien à juger : la teinte reste celle de l'app.
    /// Avec un objectif, c'est la trajectoire qui colore l'écran.
    private var verdictTint: Color {
        guard viewModel.weightGoal != nil, let trajectory = viewModel.weightTrajectory else { return HCColor.brand }
        return Self.trajectoryState(trajectory.verdict).color
    }

    // MARK: - Composition

    private func composition(_ latest: BodySnapshot) -> some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Composition", subtitle: "Les compartiments mesurés par la balance à la dernière pesée.")
            LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.md) {
                if let fatMass = latest.fatMass {
                    StatTile(style: .bodyFat, value: fatMass.formatted(.number.precision(.fractionLength(1))))
                }
                if let leanMass = latest.leanMass {
                    StatTile(style: .leanMass, value: leanMass.formatted(.number.precision(.fractionLength(1))))
                }
                if let fatShare = latest.fatShare {
                    StatTile(style: MetricStyle(title: "Taux de graisse", unit: "", systemImage: "percent", tint: Self.fatColor),
                             value: fatShare.formatted(.percent.precision(.fractionLength(1))))
                }
                if let bmi = latest.bmi {
                    StatTile(style: .bmi, value: bmi.formatted(.number.precision(.fractionLength(1))))
                }
                if let muscle = viewModel.latestMuscleMass {
                    StatTile(style: MetricStyle(title: "Muscle", unit: "kg", systemImage: "figure.strengthtraining.traditional", tint: HCColor.Metric.red),
                             value: muscle.formatted(.number.precision(.fractionLength(1))))
                }
                if let water = viewModel.latestHydration {
                    StatTile(style: MetricStyle(title: "Eau", unit: "kg", systemImage: "drop.fill", tint: HCColor.Metric.blue),
                             value: water.formatted(.number.precision(.fractionLength(1))))
                }
                if let bone = viewModel.latestBoneMass {
                    StatTile(style: MetricStyle(title: "Os", unit: "kg", systemImage: "figure.stand", tint: HCColor.Metric.gray),
                             value: bone.formatted(.number.precision(.fractionLength(1))))
                }
                if let visceral = viewModel.latestVisceralFat {
                    StatTile(style: MetricStyle(title: "Graisse viscérale", unit: "", systemImage: "exclamationmark.circle", tint: HCColor.Metric.orange),
                             value: visceral.formatted(.number.precision(.fractionLength(1))))
                }
            }
        }
    }

    // MARK: - Objectif

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Objectif")
            if let goal = viewModel.weightGoal {
                goalCard(goal)
            } else {
                invitationCard
            }
        }
    }

    private func goalCard(_ goal: WeightGoal) -> some View {
        let trajectory = viewModel.weightTrajectory
        let state = trajectory.map { Self.trajectoryState($0.verdict) } ?? .neutral
        return VStack(alignment: .leading, spacing: HCSpacing.lg) {
            HStack(alignment: .top, spacing: HCSpacing.md) {
                IconBadge(systemImage: "target", tint: state == .neutral ? HCColor.brand : state.color, size: 36)
                VStack(alignment: .leading, spacing: HCSpacing.xs) {
                    Text("\(goal.targetWeightKg.formatted(.number.precision(.fractionLength(1)))) kg pour le \(goal.targetDate.formatted(.dateTime.day().month(.wide).year().locale(HCFormat.locale)))")
                        .font(.callout.weight(.semibold))
                    if let trajectory {
                        Text(Self.trajectoryLabel(trajectory.verdict))
                            .font(.callout)
                            .foregroundStyle(state.color)
                        Text("Rythme requis \(trajectory.requiredWeeklyRateKg.formatted(.number.precision(.fractionLength(2)))) kg/semaine · \(Int(trajectory.weeksRemaining.rounded())) semaines restantes")
                            .font(.caption)
                            .foregroundStyle(HCColor.secondaryText)
                    }
                }
                Spacer(minLength: 0)
                if let trajectory {
                    Tag(text: Self.trajectoryTag(trajectory.verdict), color: state.color)
                }
            }
            Button("Supprimer l'objectif", role: .destructive) {
                showingDeleteGoalConfirmation = true
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
    }

    private var invitationCard: some View {
        HStack(alignment: .center, spacing: HCSpacing.lg) {
            IconBadge(systemImage: "target", tint: HCColor.brand, size: 36)
            VStack(alignment: .leading, spacing: HCSpacing.xs) {
                Text("Pas d'objectif de poids")
                    .font(.callout.weight(.semibold))
                Text("Fixez un poids cible et une date : l'app compare le rythme de vos pesées au rythme qu'il faudrait tenir.")
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: HCSpacing.md)
            Button("Définir un objectif…") { showingGoalSheet = true }
                .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
    }

    private func createWeightGoal(targetWeightKg: Double, targetDate: Date) {
        do {
            try viewModel.createWeightGoal(targetWeightKg: targetWeightKg, targetDate: targetDate)
            try viewModel.load(period: period)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteWeightGoal() {
        do {
            try viewModel.deleteActiveWeightGoal()
            try viewModel.load(period: period)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Libellés partagés

    static func trendLabel(_ direction: WeightDirection) -> String {
        switch direction {
        case .losing: return "Poids en baisse"
        case .gaining: return "Poids en hausse"
        case .stable: return "Poids stable"
        }
    }

    static func trajectoryLabel(_ verdict: TrajectoryVerdict) -> String {
        switch verdict {
        case .onTrack: return "En bonne voie"
        case .tooSlow: return "Rythme insuffisant pour atteindre l'objectif à temps"
        case .tooFast: return "Rythme plus rapide que nécessaire"
        }
    }

    static func trajectoryTag(_ verdict: TrajectoryVerdict) -> String {
        switch verdict {
        case .onTrack: return "En bonne voie"
        case .tooSlow: return "Trop lent"
        case .tooFast: return "Trop rapide"
        }
    }

    /// Seule la bonne voie est « bonne » ; trop vite n'est pas mieux que
    /// trop lentement, c'est une autre forme de vigilance.
    static func trajectoryState(_ verdict: TrajectoryVerdict) -> HCState {
        verdict == .onTrack ? .good : .caution
    }

    /// « +1,2 kg », « −0,8 kg » — le vrai signe moins, pas un tiret.
    static func signedKg(_ delta: Double, precision: Int = 1) -> String {
        (delta >= 0 ? "+" : "−") + abs(delta).formatted(.number.precision(.fractionLength(precision))) + " kg"
    }
}
