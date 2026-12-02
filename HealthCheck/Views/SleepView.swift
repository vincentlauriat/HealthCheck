import SwiftUI
import Charts

/// Le sommeil : le verdict de la dernière nuit en une phrase, la carte héros
/// qui le détaille (anneau, phases, faits), puis les quatorze nuits et les
/// moyennes.
struct SleepView: View {
    @ObservedObject var viewModel: SleepViewModel

    private let averageColumns = [GridItem(.adaptive(minimum: 190, maximum: 280), spacing: HCSpacing.md)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                header

                if let last = viewModel.lastNight {
                    VStack(alignment: .leading, spacing: HCSpacing.md) {
                        SectionHeader("Dernière nuit")
                        LastNightCard(night: last)
                    }
                } else {
                    EmptyState(title: "Aucune nuit trackée récemment",
                               message: "Portez votre Apple Watch la nuit puis réimportez un export Santé.",
                               systemImage: "moon.zzz")
                }

                if !viewModel.nights.isEmpty {
                    nightsChart
                    VStack(alignment: .leading, spacing: HCSpacing.md) {
                        SectionHeader("Moyennes", subtitle: "Sur les \(viewModel.nights.count) dernières nuits mesurées.")
                        averagesGrid
                    }
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }

    // MARK: - En-tête : le verdict de la nuit

    private var header: some View {
        ScreenHeader(eyebrow: eyebrowText, title: headlineText, tint: headlineTint)
    }

    private var eyebrowText: String {
        guard let night = viewModel.lastNight else { return "Sommeil" }
        return "Dernière nuit · \(HCFormat.longDate(night.night))"
    }

    /// Une phrase, pas un tableau : le qualificatif vient des mêmes seuils que
    /// l'anneau (70 / 50), la durée et le score suivent pour qu'on sache
    /// d'où il sort.
    private var headlineText: String {
        guard let night = viewModel.lastNight else {
            return "Portez votre Apple Watch la nuit pour mesurer votre sommeil."
        }
        let verdict: String
        switch HCState(score: night.score) {
        case .good: verdict = "Bonne nuit"
        case .caution: verdict = "Nuit moyenne"
        case .alert, .neutral: verdict = "Nuit courte ou agitée"
        }
        return "\(verdict) : \(SleepPhaseStyle.formatHours(night.asleepHours)) de sommeil, score \(Int(night.score.rounded()))."
    }

    private var headlineTint: Color {
        guard let night = viewModel.lastNight else { return .secondary }
        return HCState(score: night.score).color
    }

    // MARK: - Quatorze nuits

    private var nightsChart: some View {
        ChartCard("14 dernières nuits",
                  subtitle: "Profond, REM et léger empilés ; la cible est \(Int(SleepScoreEngine.targetHours)) h.") {
            Chart {
                ForEach(viewModel.nights, id: \.night) { night in
                    BarMark(x: .value("Nuit", night.night, unit: .day), y: .value("Heures", night.deepHours))
                        .foregroundStyle(by: .value("Phase", "Profond"))
                    BarMark(x: .value("Nuit", night.night, unit: .day), y: .value("Heures", night.remHours))
                        .foregroundStyle(by: .value("Phase", "REM"))
                    BarMark(x: .value("Nuit", night.night, unit: .day), y: .value("Heures", night.coreHours))
                        .foregroundStyle(by: .value("Phase", "Léger"))
                }
                RuleMark(y: .value("Cible", SleepScoreEngine.targetHours))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .foregroundStyle(HCColor.secondaryText)
                    .annotation(position: .topTrailing) {
                        Text("Cible 8 h").font(.caption2).foregroundStyle(HCColor.secondaryText)
                    }
            }
            .chartForegroundStyleScale(SleepPhaseStyle.phaseColors)
            .chartHoverReadout(points: hoverPoints, tint: MetricStyle.sleep.tint,
                               accessibilityTitle: "Durée de sommeil", format: SleepPhaseStyle.formatHours)
        }
    }

    /// Le survol lit le total dormi, pas la phase sous la souris : c'est la
    /// question qu'on se pose devant ce graphique.
    private var hoverPoints: [HoverPoint] {
        viewModel.nights.map { HoverPoint(date: $0.night, value: $0.asleepHours) }
    }

    // MARK: - Moyennes

    private var averagesGrid: some View {
        LazyVGrid(columns: averageColumns, alignment: .leading, spacing: HCSpacing.md) {
            if let avg = viewModel.averageHours {
                StatTile(style: .sleep, value: SleepPhaseStyle.formatHours(avg))
            }
            if let score = viewModel.averageScore {
                StatTile(
                    style: MetricStyle(title: "Score moyen", unit: "/100", systemImage: "gauge.with.needle", tint: HCColor.Metric.indigo),
                    value: score.formatted(.number.precision(.fractionLength(0)))
                )
            }
            if let deep = viewModel.averageDeepShare {
                StatTile(
                    style: MetricStyle(title: "Sommeil profond", unit: "", systemImage: "moon.fill", tint: SleepPhaseStyle.deepColor),
                    value: deep.formatted(.percent.precision(.fractionLength(0)))
                )
            }
            if let rem = viewModel.averageRemShare {
                StatTile(
                    style: MetricStyle(title: "Sommeil REM", unit: "", systemImage: "sparkles", tint: SleepPhaseStyle.remColor),
                    value: rem.formatted(.percent.precision(.fractionLength(0)))
                )
            }
        }
    }

}

/// La carte héros du sommeil : l'anneau à gauche, la répartition des phases
/// et quatre faits à droite. Teintée par l'état du score de la nuit.
private struct LastNightCard: View {
    let night: NightSummary

    private var tint: Color { HCState(score: night.score).color }

    private var segments: [PhaseSegment] {
        [
            PhaseSegment(label: "Profond", value: night.deepHours, color: SleepPhaseStyle.deepColor,
                         valueText: SleepPhaseStyle.formatHours(night.deepHours)),
            PhaseSegment(label: "REM", value: night.remHours, color: SleepPhaseStyle.remColor,
                         valueText: SleepPhaseStyle.formatHours(night.remHours)),
            PhaseSegment(label: "Léger", value: night.coreHours, color: SleepPhaseStyle.coreColor,
                         valueText: SleepPhaseStyle.formatHours(night.coreHours))
        ]
    }

    /// Parts rapportées au sommeil total, comme dans le score (profond ≥ 15 %,
    /// REM ≥ 20 %) : ce sont elles qu'on compare aux cibles, pas les heures.
    private func share(_ hours: Double) -> String {
        guard night.asleepHours > 0 else { return "—" }
        return (hours / night.asleepHours).formatted(.percent.precision(.fractionLength(0)))
    }

    var body: some View {
        HStack(alignment: .center, spacing: HCSpacing.xl) {
            VStack(spacing: HCSpacing.sm) {
                ScoreRing(score: night.score, label: "Score de sommeil", size: .medium)
                Text("Score de sommeil")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 140)

            VStack(alignment: .leading, spacing: HCSpacing.lg) {
                PhaseBar(segments: segments)
                HStack(spacing: HCSpacing.xl) {
                    fact("Durée totale", SleepPhaseStyle.formatHours(night.asleepHours))
                    fact("Profond", share(night.deepHours))
                    fact("REM", share(night.remHours))
                    fact("Réveils", "\(night.awakeCount)")
                    Spacer(minLength: 0)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .hcHeroCard(tint: tint)
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).hcEyebrow()
            Text(value).font(HCType.metricSmall).monospacedDigit()
        }
    }
}
