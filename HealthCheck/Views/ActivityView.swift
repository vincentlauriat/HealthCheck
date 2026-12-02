import SwiftUI
import Charts

/// L'effort : le verdict du jour en une phrase, la carte héros (anneau et
/// zones cardiaques), puis les quatorze derniers jours.
struct ActivityView: View {
    @ObservedObject var viewModel: ActivityViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                header

                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Effort du jour", subtitle: maxHeartRateNote)
                    TodayStrainCard(strain: viewModel.today,
                                    activeEnergy: viewModel.todayActiveEnergy,
                                    exerciseMinutes: viewModel.todayExerciseMinutes)
                }

                if !viewModel.history.isEmpty {
                    historyChart
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }

    // MARK: - En-tête : le verdict du jour

    private var header: some View {
        ScreenHeader(
            eyebrow: "Effort du jour · \(HCFormat.longDate(viewModel.today?.day ?? .now))",
            title: headlineText,
            tint: Self.severityColor(viewModel.today?.score ?? 0)
        )
    }

    /// Le libellé du moteur, puis les deux chiffres qui le rendent concret.
    /// Sans kcal ni minutes, le libellé seul suffit : « Journée légère. »
    private var headlineText: String {
        let label = StrainEngine.label(for: viewModel.today?.score ?? 0)
        guard let energy = viewModel.todayActiveEnergy, let exercise = viewModel.todayExerciseMinutes else {
            return "\(label)."
        }
        return "\(label) : \(Int(energy.rounded())) kcal actives, \(Int(exercise.rounded())) min d'exercice."
    }

    private var maxHeartRateNote: String? {
        viewModel.maxHeartRate.map { "Zones basées sur votre FC max observée : \(Int($0)) bpm." }
    }

    /// Pour l'effort, les couleurs d'état lisent l'intensité, pas la qualité :
    /// rouge dit « journée intense », ce qui peut être exactement ce qui était
    /// prévu. On garde les seuils historiques (70 / 40), différents de ceux des
    /// scores de forme, parce qu'un effort de 40 est déjà soutenu.
    static func severityColor(_ score: Double) -> Color {
        switch score {
        case 70...: return HCColor.alert
        case 40..<70: return HCColor.caution
        default: return HCColor.good
        }
    }

    // MARK: - Quatorze jours

    private var historyChart: some View {
        ChartCard("14 derniers jours", subtitle: "Score d'effort quotidien, coloré par intensité.", height: 180) {
            Chart(viewModel.history, id: \.day) { day in
                BarMark(x: .value("Jour", day.day, unit: .day), y: .value("Effort", day.score))
                    .foregroundStyle(Self.severityColor(day.score))
                    .cornerRadius(3)
            }
            .chartYScale(domain: 0...100)
            .chartHoverReadout(points: viewModel.history.map { HoverPoint(date: $0.day, value: $0.score) },
                               tint: HCColor.brand, accessibilityTitle: "Effort des derniers jours") { "Score \(Int($0.rounded()))" }
        }
    }
}

/// La carte héros de l'effort : l'anneau et son libellé à gauche, les minutes
/// par zone cardiaque à droite. Teintée par l'intensité du jour.
private struct TodayStrainCard: View {
    let strain: DayStrain?
    let activeEnergy: Double?
    let exerciseMinutes: Double?

    private var score: Double { strain?.score ?? 0 }
    private var tint: Color { ActivityView.severityColor(score) }

    var body: some View {
        HStack(alignment: .center, spacing: HCSpacing.xl) {
            VStack(spacing: HCSpacing.sm) {
                // L'anneau juge sur les seuils communs 70 / 50 ; ici un score
                // élevé est une journée intense, et la teinte de la carte le
                // dit avec l'échelle propre à l'effort.
                ScoreRing(score: score, label: "Effort du jour", size: .medium)
                Text(StrainEngine.label(for: score))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
            }
            .frame(width: 140)

            VStack(alignment: .leading, spacing: HCSpacing.md) {
                ZoneBars(minutes: strain?.zoneMinutes ?? [0, 0, 0, 0, 0])
                if let activeEnergy, let exerciseMinutes {
                    HStack(spacing: HCSpacing.lg) {
                        StatText("\(Int(activeEnergy.rounded())) kcal actives", systemImage: MetricStyle.activeEnergy.systemImage)
                        StatText("\(Int(exerciseMinutes.rounded())) min d'exercice", systemImage: MetricStyle.exercise.systemImage)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .hcHeroCard(tint: tint)
    }
}
