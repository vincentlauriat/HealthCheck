import SwiftUI
import Charts

/// Les tendances : quatre séries longues côte à côte, sur une période
/// choisie dans l'en-tête de la grille.
struct TrendsView: View {
    @ObservedObject var viewModel: TrendsViewModel
    @State private var period: TrendPeriod = .sixMonths

    /// `TrendPeriod` n'est pas `CaseIterable` : l'ordre d'affichage est un
    /// choix d'interface, du plus court au plus long.
    private static let periods: [TrendPeriod] = [.oneWeek, .oneMonth, .threeMonths, .sixMonths, .oneYear, .all]

    private let columns = [GridItem(.adaptive(minimum: 440), spacing: HCSpacing.lg)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                ScreenHeader(
                    eyebrow: "Tendances",
                    title: "FC repos, poids, VO₂ max et sommeil sur \(periodLabel).",
                    tint: HCColor.brand
                )

                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Séries", subtitle: "Courbe lissée, moyenne mobile sur 7 points en pointillés.") {
                        Picker("Période", selection: $period) {
                            ForEach(Self.periods, id: \.self) { period in
                                Text(period.label).tag(period)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .fixedSize()
                    }

                    LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.lg) {
                        TrendChartCard(style: .restingHeartRate, points: viewModel.restingHeartRate, valuePrecision: 0)
                        TrendChartCard(style: .weight, points: viewModel.weight, valuePrecision: 1)
                        TrendChartCard(style: .vo2Max, points: viewModel.vo2Max, valuePrecision: 1)
                        TrendChartCard(style: .sleep, points: viewModel.sleepHours, valuePrecision: 1)
                    }
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load(period: period) } }
        .onChange(of: period) { _, newPeriod in
            try? viewModel.load(period: newPeriod)
        }
    }

    /// « 6 mois » devient « les 6 derniers mois » dans la phrase ; « Tout »
    /// devient « tout l'historique ».
    private var periodLabel: String {
        switch period {
        case .oneWeek: return "la dernière semaine"
        case .oneMonth: return "le dernier mois"
        case .threeMonths: return "les 3 derniers mois"
        case .sixMonths: return "les 6 derniers mois"
        case .oneYear: return "la dernière année"
        case .all: return "tout l'historique"
        }
    }
}

/// Carte de tendance : en-tête (titre, dernière valeur et sa date), graphique
/// en aire dégradée + courbe lissée, moyenne mobile 7 points en pointillés
/// quand la série est assez longue pour qu'un lissage ait du sens, lecture
/// au survol et bandeau min · moyenne · max.
struct TrendChartCard: View {
    let style: MetricStyle
    let points: [TrendPoint]
    let valuePrecision: Int

    private var smoothed: [TrendPoint] { TrendsViewModel.movingAverage(points) }
    private var values: [Double] { points.map(\.value) }

    /// Plancher de l'aire : légèrement sous le minimum de la série. Une aire
    /// ancrée à 0 forcerait l'axe à inclure 0 — illisible pour un poids qui
    /// varie entre 88 et 91 kg.
    private var areaFloor: Double {
        guard let min = values.min(), let max = values.max() else { return 0 }
        let floor = max > min ? min - (max - min) * 0.08 : min - 1
        // Une série positive (heures de sommeil proches de zéro) ne doit pas
        // tirer l'axe sous zéro : « −5 h de sommeil » n'existe pas.
        return min >= 0 ? Swift.max(floor, 0) : floor
    }

    // Le grand nombre est la dernière mesure, pas une moyenne : sans la date
    // il se lit comme la VO₂ max « courante » et contredit la moyenne 30 jours
    // affichée ailleurs sous le même libellé. 17 jours mesurés sur 30, le
    // dernier point peut avoir plusieurs jours.
    private var subtitle: String? {
        points.last.map { "Dernière mesure le \(HCFormat.longDate($0.date))." }
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...valuePrecision)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader(style.title, subtitle: subtitle) {
                if let latest = points.last {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        IconBadge(systemImage: style.systemImage, tint: style.tint, size: 22)
                        Text(format(latest.value))
                            .font(HCType.metricSmall)
                            .monospacedDigit()
                        Text(style.unit)
                            .font(.caption)
                            .foregroundStyle(HCColor.secondaryText)
                    }
                } else {
                    IconBadge(systemImage: style.systemImage, tint: style.tint, size: 22)
                }
            }

            if points.isEmpty {
                ContentUnavailableView {
                    Label("Aucune donnée sur cette période", systemImage: style.systemImage)
                } description: {
                    Text("Importez un export plus récent ou élargissez la période.")
                }
                .frame(height: 180)
            } else {
                chart
                    .frame(height: 180)
                SeriesStatsStrip(values: values, unit: style.unit, precision: valuePrecision)
            }
        }
        .hcCard()
    }

    private var chart: some View {
        Chart {
            ForEach(points, id: \.date) { point in
                AreaMark(
                    x: .value("Date", point.date),
                    yStart: .value("Plancher", areaFloor),
                    yEnd: .value(style.title, point.value)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [style.tint.opacity(0.3), style.tint.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Date", point.date),
                    y: .value(style.title, point.value)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(style.tint)
                .lineStyle(StrokeStyle(lineWidth: 2))
            }

            ForEach(smoothed, id: \.date) { point in
                LineMark(
                    x: .value("Date", point.date),
                    y: .value("Moyenne 7 j", point.value),
                    series: .value("Série", "Moyenne 7 j")
                )
                .foregroundStyle(HCColor.secondaryText)
                .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartHoverReadout(points: points.map { HoverPoint(date: $0.date, value: $0.value) },
                           tint: style.tint, accessibilityTitle: style.title) { value in
            style.unit.isEmpty ? format(value) : "\(format(value)) \(style.unit)"
        }
    }
}
