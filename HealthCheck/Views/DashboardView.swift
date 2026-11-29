import SwiftUI

/// L'accueil : une phrase, un anneau, les chiffres du jour avec leur
/// semaine en filigrane. Tout le reste de l'app détaille ce qui est ici.
struct DashboardView: View {
    @ObservedObject var viewModel: DashboardViewModel

    private let weekColumns = [GridItem(.adaptive(minimum: 190, maximum: 280), spacing: HCSpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                header

                HStack(alignment: .top, spacing: HCSpacing.lg) {
                    readinessColumn
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    todayColumn
                        .frame(width: HCLayout.sideColumnWidth)
                }

                if !viewModel.insights.isEmpty {
                    VStack(alignment: .leading, spacing: HCSpacing.md) {
                        SectionHeader("Observations", subtitle: "Ce que les 30 derniers jours disent de vous.")
                        InsightList(insights: viewModel.insights)
                    }
                }

                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Cette semaine",
                                  subtitle: viewModel.lastWeek != nil
                                      ? "Comparée à la même portion écoulée de la semaine dernière."
                                      : nil)
                    weekGrid
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }

    // MARK: - En-tête : la phrase du jour

    private var header: some View {
        ScreenHeader(
            eyebrow: HCFormat.capitalized(HCFormat.longDate(.now)),
            title: headlineText,
            tint: headlineTint
        )
    }

    private var headlineText: String {
        if let advice = viewModel.dailyAdvice { return advice.message }
        if let readiness = viewModel.readiness, !readiness.isConclusive {
            return "Le score de forme se construit : il manque encore des mesures pour conclure."
        }
        if viewModel.today == nil {
            return "Importez un export Apple Santé ou appairez votre iPhone pour commencer."
        }
        return "Pas assez d'historique pour un conseil du jour : encore quelques jours de mesures."
    }

    private var headlineTint: Color {
        guard let advice = viewModel.dailyAdvice else { return .secondary }
        switch advice.tier {
        case .repos: return HCColor.caution
        case .prudence: return HCColor.brand
        case .opportunite: return HCColor.good
        }
    }

    // MARK: - Forme du jour

    @ViewBuilder
    private var readinessColumn: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Forme du jour") {
                if let advice = viewModel.dailyAdvice {
                    Tag(text: adviceTierLabel(advice.tier), color: headlineTint)
                }
            }
            if let readiness = viewModel.readiness {
                ReadinessCard(readiness: readiness)
            } else {
                EmptyState(title: "Pas encore de score",
                           message: "Le score de forme compare chaque matin à vos 30 derniers jours. Il apparaît après quelques jours de données de sommeil et de fréquence cardiaque.",
                           systemImage: "heart.text.square")
            }
        }
    }

    private func adviceTierLabel(_ tier: AdviceTier) -> String {
        switch tier {
        case .repos: return "Repos conseillé"
        case .prudence: return "Prudence"
        case .opportunite: return "Opportunité"
        }
    }

    // MARK: - Aujourd'hui

    private var todayColumn: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Aujourd'hui", subtitle: "Et les 7 derniers jours en filigrane.")
            if let today = viewModel.today {
                VStack(spacing: HCSpacing.md) {
                    StatTile(style: .steps,
                             value: today.steps.formatted(.number.precision(.fractionLength(0))),
                             sparkline: series(\.steps), layout: .compact)
                    Divider()
                    StatTile(style: .distance,
                             value: today.distanceKm.formatted(.number.precision(.fractionLength(0...1))),
                             sparkline: series(\.distanceKm), layout: .compact)
                    Divider()
                    StatTile(style: .activeEnergy,
                             value: today.activeEnergyKcal.formatted(.number.precision(.fractionLength(0))),
                             sparkline: series(\.activeEnergyKcal), layout: .compact)
                    Divider()
                    StatTile(style: .exercise,
                             value: today.exerciseMinutes.formatted(.number.precision(.fractionLength(0))),
                             sparkline: series(\.exerciseMinutes), layout: .compact)
                    Divider()
                    StatTile(style: .restingHeartRate,
                             value: today.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—",
                             sparkline: restingHeartRateSeries, layout: .compact)
                }
                .hcCard()
            } else {
                EmptyState(title: "Aucune donnée",
                           message: "Importez un export Apple Santé pour voir vos métriques.",
                           systemImage: "heart.text.square")
            }
        }
    }

    private func series(_ keyPath: KeyPath<PeriodSummary, Double>) -> [Double]? {
        let values = viewModel.recentDays.map { $0.summary[keyPath: keyPath] }
        return values.contains { $0 > 0 } ? values : nil
    }

    /// La FC repos n'est pas mesurée chaque jour : la sparkline ne garde que
    /// les jours où elle l'a été, plutôt que de dessiner des zéros.
    private var restingHeartRateSeries: [Double]? {
        let values = viewModel.recentDays.compactMap(\.summary.restingHeartRate)
        return values.count > 1 ? values : nil
    }

    // MARK: - Cette semaine

    @ViewBuilder
    private var weekGrid: some View {
        if let summary = viewModel.thisWeek {
            let reference = viewModel.lastWeek
            LazyVGrid(columns: weekColumns, alignment: .leading, spacing: HCSpacing.md) {
                StatTile(style: .steps,
                         value: summary.steps.formatted(.number.precision(.fractionLength(0))),
                         delta: relativeDelta(summary.steps, reference?.steps))
                StatTile(style: .distance,
                         value: summary.distanceKm.formatted(.number.precision(.fractionLength(0...1))),
                         delta: relativeDelta(summary.distanceKm, reference?.distanceKm))
                StatTile(style: .activeEnergy,
                         value: summary.activeEnergyKcal.formatted(.number.precision(.fractionLength(0))),
                         delta: relativeDelta(summary.activeEnergyKcal, reference?.activeEnergyKcal))
                StatTile(style: .exercise,
                         value: summary.exerciseMinutes.formatted(.number.precision(.fractionLength(0))),
                         delta: relativeDelta(summary.exerciseMinutes, reference?.exerciseMinutes))
                StatTile(style: .restingHeartRate,
                         value: summary.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—")
            }
        } else {
            EmptyState(title: "Aucune donnée cette semaine",
                       message: "Importez un export Apple Santé pour voir vos métriques.",
                       systemImage: "calendar")
        }
    }

    private func relativeDelta(_ current: Double, _ previous: Double?) -> Double? {
        guard let previous, previous > 0 else { return nil }
        return (current - previous) / previous
    }
}
