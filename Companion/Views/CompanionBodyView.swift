import SwiftUI
import Charts

/// Les blocs du Corps auxquels le défilement peut revenir après une rotation
/// ou un pli (`scrollMemory`).
enum BodyBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, hero, composition, goal, history

    /// Sur le Corps large, la composition partage la rangée de la carte
    /// héros : c'est elle qu'on retrouve en tête.
    func resolved(wide: Bool) -> BodyBlock {
        wide && self == .composition ? .hero : self
    }
}

/// Onglet « Corps » : poids et masse grasse seulement. Ni Sankey ni
/// composition corporelle — muscle, eau, os et graisse viscérale ne
/// transitent que par l'API Withings, que l'iPhone n'appelle pas (spec §6).
/// Ces données restent sur l'iPhone : rien n'en part vers le Mac.
///
/// La date de la dernière pesée est affichée en clair et non déduite : la
/// synchro Withings → Santé est en panne depuis le 18 juin 2026, donc l'écran
/// montre couramment une valeur de plusieurs semaines. La donner pour la
/// valeur du jour serait le vrai défaut.
struct CompanionBodyView: View {
    @ObservedObject var viewModel: BodyViewModel

    /// Le sélecteur lit la période réellement chargée, jamais un état
    /// local : un état local repartirait de sa valeur par défaut à chaque
    /// reconstruction de l'écran (rotation, pli, retour sur l'onglet) alors
    /// que le view model garde son historique.
    private var period: Binding<TrendPeriod> {
        Binding(get: { BodyContent.shownPeriod(loaded: viewModel.loadedPeriod) },
                set: { try? viewModel.load(period: $0) })
    }

    var body: some View {
        ScrollView {
            BodyContent(viewModel: viewModel, period: period)
                .hcScreen()
        }
        .scrollMemory(BodyBlock.self, key: CompanionSceneStorage.scroll(.body),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { try? viewModel.load(period: period.wrappedValue) } }
        .refreshable { try? viewModel.load(period: period.wrappedValue) }
    }
}

/// Le contenu du Corps, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : une colonne — en-tête, carte héros, composition, objectif,
/// historique. Large : la carte héros à côté de la colonne de composition
/// (260 points), puis l'objectif et l'historique sur toute la largeur.
struct BodyContent: View {
    @ObservedObject var viewModel: BodyViewModel
    @Binding var period: TrendPeriod

    @Environment(\.isWideLayout) private var isWide

    /// Couleurs d'identité des deux compartiments, comme sur le Mac
    /// (`BodyView`) : la graisse magenta (loin de l'ambre « vigilance »), le maigre cyan. Pas des jugements.
    static let fatColor = HCColor.Metric.magenta
    static let leanColor = HCColor.Metric.cyan

    /// La période affichée : celle de l'historique chargé, trois mois avant
    /// le premier chargement.
    static func shownPeriod(loaded: TrendPeriod?) -> TrendPeriod {
        loaded ?? .threeMonths
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            CompanionScreenHeader(section: .body,
                                  verdict: viewModel.latest.map(headline),
                                  tint: viewModel.latest == nil ? nil : verdictTint,
                                  eyebrow: viewModel.latest.map { "Dernière pesée · \(HCFormat.longDate($0.day))" })
                .id(BodyBlock.header)

            // Trois états distincts, et pas deux : avant la fin du premier
            // chargement, `latest` est nul sans que ce soit une absence de
            // données. Le confondre avec le cas « aucune pesée » afficherait
            // une carte vide et un graphique vide le temps de la lecture.
            if !viewModel.hasLoaded {
                ProgressView().frame(maxWidth: .infinity).padding(.vertical, 40)
            } else if let latest = viewModel.latest {
                if isWide {
                    HStack(alignment: .top, spacing: HCSpacing.lg) {
                        hero(latest)
                            .frame(maxWidth: .infinity, alignment: .topLeading)
                        if Self.hasComposition(latest) {
                            composition(latest)
                                .frame(width: HCLayout.sideColumnWidth)
                        }
                    }
                    .id(BodyBlock.hero)
                } else {
                    hero(latest).id(BodyBlock.hero)
                    if Self.hasComposition(latest) {
                        composition(latest).id(BodyBlock.composition)
                    }
                }
                if let goal = viewModel.weightGoal, let trajectory = viewModel.weightTrajectory {
                    goalSection(goal, trajectory).id(BodyBlock.goal)
                }
                history.id(BodyBlock.history)
            } else {
                EmptyState(title: "Aucune pesée",
                           message: "Aucune pesée n'a été trouvée dans Santé. Vérifiez que HealthCheck a bien l'autorisation de lire le poids, dans Réglages › Santé › Accès aux données.",
                           systemImage: "scalemass")
            }
        }
        .scrollTargetLayout()
    }

    // MARK: - La phrase de l'écran

    /// « 87,4 kg, poids stable : −0,8 kg sur 30 jours. » — la phrase du Mac.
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

    // MARK: - Carte héros

    private func hero(_ latest: BodySnapshot) -> some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            VStack(alignment: .leading, spacing: HCSpacing.sm) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(latest.weight.formatted(.number.precision(.fractionLength(1))))
                        .font(HCType.display)
                        .monospacedDigit()
                    Text("kg").font(.title3).foregroundStyle(HCColor.secondaryText)
                }
                Text("Dernière pesée le \(latest.day.formatted(.dateTime.day().month(.wide).year()))")
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                deltaLine(viewModel.weightDelta30d, label: "sur 30 jours")
                deltaLine(viewModel.weightDelta1y, label: "sur 1 an")
            }

            if let fatMass = latest.fatMass, let leanMass = latest.leanMass {
                PhaseBar(segments: [
                    PhaseSegment(label: "Maigre", value: leanMass, color: Self.leanColor,
                                 valueText: Self.kg(leanMass)),
                    PhaseSegment(label: "Graisse", value: fatMass, color: Self.fatColor,
                                 valueText: "\(Self.kg(fatMass)) (\((fatMass / latest.weight).formatted(.percent.precision(.fractionLength(1)))))")
                ])
            }

            if let trend = viewModel.weightTrend {
                HStack(alignment: .firstTextBaseline, spacing: HCSpacing.sm) {
                    Text(Self.trendLabel(trend.direction))
                        .font(.callout.weight(.semibold))
                    Text("\(trend.weeklyRateKg >= 0 ? "+" : "")\(trend.weeklyRateKg.formatted(.number.precision(.fractionLength(2)))) kg/semaine")
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(HCColor.secondaryText)
                }
            }

            if let alert = viewModel.weightSafetyAlert {
                InlineAlert(alert)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcHeroCard(tint: verdictTint, padding: HCSpacing.lg)
    }

    /// En kilos, pas en pourcentage : c'est ainsi qu'un poids se lit. La
    /// couleur suit `deltaTone` : elle ne juge que face à un objectif.
    @ViewBuilder
    private func deltaLine(_ delta: Double?, label: String) -> some View {
        if let delta, let latest = viewModel.latest {
            let tone = Self.deltaTone(delta: delta, latestKg: latest.weight,
                                      targetKg: viewModel.weightGoal?.targetWeightKg)
            HStack(spacing: 4) {
                if tone != .unchanged {
                    Image(systemName: delta >= 0 ? "arrow.up.right" : "arrow.down.right")
                        .font(.caption2.weight(.bold))
                }
                Text(tone == .unchanged ? Self.kg(0) : Self.signedKg(delta))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                Text(label).font(.caption).foregroundStyle(Color.secondary)
            }
            .foregroundStyle(tone.color)
            .accessibilityElement(children: .combine)
        }
    }

    /// Ce que dit une variation de poids.
    enum DeltaTone: Equatable {
        /// Moins de 0,05 kg : s'affiche « 0,0 kg », sans flèche.
        case unchanged
        /// Une variation, sans objectif pour la juger.
        case neutral
        /// Rapproche de l'objectif.
        case towardGoal
        /// Éloigne de l'objectif : vigilance, pas alerte.
        case awayFromGoal

        var color: Color {
            switch self {
            case .unchanged, .neutral: return .secondary
            case .towardGoal: return HCColor.good
            case .awayFromGoal: return HCColor.caution
            }
        }
    }

    /// Sans objectif, prendre ou perdre du poids n'est ni bon ni mauvais :
    /// la variation reste neutre. Avec un objectif, elle est bonne si le
    /// poids d'aujourd'hui en est plus proche que celui d'avant
    /// (`latestKg - delta`), en vigilance sinon.
    static func deltaTone(delta: Double, latestKg: Double, targetKg: Double?) -> DeltaTone {
        guard abs(delta) >= 0.05 else { return .unchanged }
        guard let targetKg else { return .neutral }
        let before = latestKg - delta
        return abs(targetKg - latestKg) < abs(targetKg - before) ? .towardGoal : .awayFromGoal
    }

    // MARK: - Composition

    /// Chaque chiffre n'apparaît que s'il existe : une masse grasse absente
    /// n'est pas une masse grasse nulle.
    static func hasComposition(_ latest: BodySnapshot) -> Bool {
        latest.fatShare != nil || latest.leanMass != nil || latest.bmi != nil
    }

    private func composition(_ latest: BodySnapshot) -> some View {
        // L'en-tête dans la carte : en large, elle part de la même hauteur
        // que la carte héros.
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Composition", subtitle: "À la dernière pesée.")
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                if let fatMass = latest.fatMass {
                    StatTile(style: .bodyFat, value: fatMass.formatted(.number.precision(.fractionLength(1))),
                             layout: .compact)
                }
                if let leanMass = latest.leanMass {
                    StatTile(style: .leanMass, value: leanMass.formatted(.number.precision(.fractionLength(1))),
                             layout: .compact)
                }
                if let fatShare = latest.fatShare {
                    StatTile(style: MetricStyle(title: "Taux de graisse", unit: "", systemImage: "percent", tint: Self.fatColor),
                             value: fatShare.formatted(.percent.precision(.fractionLength(1))), layout: .compact)
                }
                if let bmi = latest.bmi {
                    StatTile(style: .bmi, value: bmi.formatted(.number.precision(.fractionLength(1))), layout: .compact)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
    }

    // MARK: - Objectif

    /// En lecture seule : l'objectif se fixe sur le Mac.
    private func goalSection(_ goal: WeightGoal, _ trajectory: WeightTrajectory) -> some View {
        let state = Self.trajectoryState(trajectory.verdict)
        return VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Objectif de poids")
            HStack(alignment: .top, spacing: HCSpacing.md) {
                IconBadge(systemImage: "target", tint: state.color, size: 36)
                VStack(alignment: .leading, spacing: HCSpacing.xs) {
                    Text("\(goal.targetWeightKg.formatted(.number.precision(.fractionLength(1)))) kg pour le \(goal.targetDate.formatted(.dateTime.day().month(.wide).year().locale(HCFormat.locale)))")
                        .font(.callout.weight(.semibold))
                    Text(Self.trajectoryLabel(trajectory.verdict))
                        .font(.callout)
                        .foregroundStyle(state.color)
                    Text("\(trajectory.requiredWeeklyRateKg.formatted(.number.precision(.fractionLength(2)))) kg/semaine sur \(trajectory.weeksRemaining.formatted(.number.precision(.fractionLength(0)))) semaines")
                        .font(.caption)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hcCard()
        }
    }

    // MARK: - Historique

    private static let historySubtitle = "Une variation de 2 kg doit se voir : l'axe est resserré sur la zone utile."

    private var history: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            // Large : le sélecteur dans l'en-tête, comme sur le Mac. Étroit :
            // dessous, sur toute la largeur.
            if isWide {
                SectionHeader("Historique", subtitle: Self.historySubtitle) {
                    periodPicker.fixedSize()
                }
            } else {
                SectionHeader("Historique", subtitle: Self.historySubtitle)
                periodPicker
            }
            ChartCard(MetricStyle.weight.title, height: 180) {
                if viewModel.snapshots.isEmpty {
                    Text("Aucune pesée sur cette période.")
                        .font(.callout)
                        .foregroundStyle(HCColor.secondaryText)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    Chart(viewModel.snapshots, id: \.day) { snapshot in
                        LineMark(x: .value("Date", snapshot.day), y: .value("Poids", snapshot.weight))
                            .interpolationMethod(.catmullRom)
                            .foregroundStyle(MetricStyle.weight.tint)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                    .chartYScale(domain: .automatic(includesZero: false))
                    .chartReadout(points: viewModel.snapshots.map { HoverPoint(date: $0.day, value: $0.weight) },
                                  tint: MetricStyle.weight.tint, accessibilityTitle: "Poids") { Self.kg($0) }
                }
            }
        }
    }

    private var periodPicker: some View {
        Picker("Période", selection: $period) {
            ForEach(TrendPeriod.companionCases, id: \.self) { period in
                Text(period.label).tag(period)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        // Un changement de période redessine tout l'écran : un cran léger le
        // confirme. Le système le tait si les vibrations sont coupées.
        .sensoryFeedback(.selection, trigger: period)
    }

    // MARK: - Libellés (ceux du Mac, `BodyView`, qui est propre au Mac)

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

    /// Seule la bonne voie est « bonne » ; trop vite n'est pas mieux que
    /// trop lentement, c'est une autre forme de vigilance.
    static func trajectoryState(_ verdict: TrajectoryVerdict) -> HCState {
        verdict == .onTrack ? .good : .caution
    }

    /// « +1,2 kg », « −0,8 kg » — le vrai signe moins, pas un tiret.
    static func signedKg(_ delta: Double) -> String {
        (delta >= 0 ? "+" : "−") + abs(delta).formatted(.number.precision(.fractionLength(1))) + " kg"
    }

    static func kg(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1)))) kg"
    }
}
