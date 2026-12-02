import SwiftUI
import Charts

/// Les blocs des Tendances auxquels le défilement peut revenir après une
/// rotation ou un pli (`scrollMemory`).
enum TrendsBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, restingHeartRate, weight, vo2Max, sleep

    /// Sur les Tendances larges, les courbes vont par deux : FC repos et
    /// poids sur une rangée, VO₂max et sommeil sur la suivante. La carte de
    /// droite se retrouve par sa rangée.
    func resolved(wide: Bool) -> TrendsBlock {
        guard wide else { return self }
        switch self {
        case .weight: return .restingHeartRate
        case .sleep: return .vo2Max
        default: return self
        }
    }
}

/// Sous-écran « Tendances » de l'Accueil : quatre courbes sur une période
/// choisie, bornée à ce que l'iPhone possède réellement. Le contenu est dans
/// `TrendsContent` ; cet écran porte le défilement, sa mémoire, la période et
/// les rafraîchissements.
struct CompanionTrendsView: View {
    @ObservedObject var viewModel: TrendsViewModel

    /// Le sélecteur et la phrase d'en-tête lisent la période réellement
    /// chargée, jamais un état local : un état local repartirait de sa valeur
    /// par défaut à chaque reconstruction de l'écran (rotation, pli, retour
    /// sur l'onglet) alors que le view model garde ses séries.
    private var period: Binding<TrendPeriod> {
        Binding(get: { TrendsContent.shownPeriod(loaded: viewModel.loadedPeriod) },
                set: { try? viewModel.load(period: $0) })
    }

    var body: some View {
        ScrollView {
            TrendsContent(viewModel: viewModel, period: period)
                .hcScreen()
        }
        .scrollMemory(TrendsBlock.self, key: CompanionSceneStorage.scroll(.trends),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { try? viewModel.load(period: period.wrappedValue) } }
        .refreshable { try? viewModel.load(period: period.wrappedValue) }
    }
}

/// Le contenu des Tendances, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : une colonne, dans l'ordre FC repos, poids, VO₂ max, sommeil.
/// Large : la grille de deux du Mac, rangée par rangée pour que les deux
/// cartes d'une rangée partent de la même hauteur.
struct TrendsContent: View {
    @ObservedObject var viewModel: TrendsViewModel
    @Binding var period: TrendPeriod

    @Environment(\.isWideLayout) private var isWide

    /// La période affichée : celle des séries chargées, trois mois avant le
    /// premier chargement.
    static func shownPeriod(loaded: TrendPeriod?) -> TrendPeriod {
        loaded ?? .threeMonths
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                CompanionScreenHeader(section: .trends,
                                      verdict: "FC repos, poids, VO₂max et sommeil sur \(Self.periodPhrase(period)).",
                                      tint: HCColor.brand)
                seriesHeader
            }
            .id(TrendsBlock.header)

            if isWide {
                // Chaque rangée est un enfant direct de la pile : c'est elle
                // que `scrollMemory` suit et retrouve.
                row {
                    card(.restingHeartRate, viewModel.restingHeartRate, precision: 0, block: .restingHeartRate)
                    card(.weight, viewModel.weight, block: .weight)
                }
                    .id(TrendsBlock.restingHeartRate)
                row {
                    card(.vo2Max, viewModel.vo2Max, block: .vo2Max)
                    card(.sleep, viewModel.sleepHours, block: .sleep)
                }
                    .id(TrendsBlock.vo2Max)
            } else {
                card(.restingHeartRate, viewModel.restingHeartRate, precision: 0, block: .restingHeartRate)
                    .id(TrendsBlock.restingHeartRate)
                card(.weight, viewModel.weight, block: .weight).id(TrendsBlock.weight)
                card(.vo2Max, viewModel.vo2Max, block: .vo2Max).id(TrendsBlock.vo2Max)
                card(.sleep, viewModel.sleepHours, block: .sleep).id(TrendsBlock.sleep)
            }
        }
        .scrollTargetLayout()
    }

    // MARK: - En-tête de la grille

    private static let subtitle = "Courbe lissée, moyenne mobile sur 7 points en pointillés."

    /// Large : le sélecteur dans l'en-tête, comme sur le Mac. Étroit : il
    /// passe dessous, sur toute la largeur — à côté du sous-titre, il
    /// l'écraserait sur trois mots par ligne.
    @ViewBuilder
    private var seriesHeader: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            if isWide {
                SectionHeader("Séries", subtitle: Self.subtitle) {
                    periodPicker.fixedSize()
                }
            } else {
                SectionHeader("Séries", subtitle: Self.subtitle)
                periodPicker
            }
            historyDepthNote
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

    /// Affichée seulement quand les données commencent après la période
    /// demandée : sinon elle n'apprendrait rien.
    @ViewBuilder
    private var historyDepthNote: some View {
        if let earliest = Self.historyStart(earliest: viewModel.earliestMeasurement, period: period,
                                            now: viewModel.now(), calendar: viewModel.calendar) {
            Label("Mesures disponibles depuis le \(earliest.formatted(.dateTime.day().month(.wide).year()))",
                  systemImage: "info.circle")
                .font(.caption)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
        }
    }

    /// La date à annoncer quand les mesures commencent après le début de la
    /// période, `nil` sinon. La tolérance d'un jour évite la mention pour
    /// l'écart d'arrondi entre le début de période et le premier échantillon
    /// du jour.
    static func historyStart(earliest: Date?, period: TrendPeriod, now: Date, calendar: Calendar) -> Date? {
        guard let earliest,
              earliest > period.startDate(now: now, calendar: calendar).addingTimeInterval(86_400) else { return nil }
        return earliest
    }

    /// « 3 mois » devient « les 3 derniers mois » dans la phrase, comme sur
    /// le Mac (`TrendsView.periodLabel`).
    static func periodPhrase(_ period: TrendPeriod) -> String {
        switch period {
        case .oneWeek: return "la dernière semaine"
        case .oneMonth: return "le dernier mois"
        case .threeMonths: return "les 3 derniers mois"
        case .sixMonths: return "les 6 derniers mois"
        case .oneYear: return "la dernière année"
        case .all: return "tout l'historique"
        }
    }

    // MARK: - Cartes

    /// Deux cartes côte à côte, à la même hauteur. Chaque carte prend la
    /// moitié de la rangée quel que soit son contenu (`minWidth: 0`) : sans
    /// cela, la plus chargée s'élargit et les gouttières ne s'alignent plus
    /// d'une rangée à l'autre.
    private func row<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        HStack(alignment: .top, spacing: HCSpacing.lg) { content() }
            .fixedSize(horizontal: false, vertical: true)
    }

    private func card(_ style: MetricStyle, _ points: [TrendPoint], precision: Int = 1,
                      block: TrendsBlock) -> some View {
        // En large, les deux cartes d'une rangée ont la même hauteur.
        TrendSeriesCard(style: style, points: points, precision: precision, fillsHeight: isWide,
                        chartIdentifier: "trends.chart.\(block.rawValue)")
            .frame(minWidth: 0, maxWidth: .infinity)
    }
}

/// Une série : son nom et sa dernière mesure datée, la courbe et sa moyenne
/// mobile lisibles au toucher, puis le bandeau min · moyenne · max.
private struct TrendSeriesCard: View {
    let style: MetricStyle
    let points: [TrendPoint]
    let precision: Int
    var fillsHeight = false
    /// Tests d'interface seulement : sans effet sur VoiceOver.
    var chartIdentifier = ""

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...precision)))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            // Le grand nombre est la dernière mesure, pas une moyenne : sans
            // la date il se lit comme la VO₂ max « courante » et contredit la
            // moyenne 30 jours affichée ailleurs sous le même libellé. 17
            // jours mesurés sur 30, le dernier point peut avoir plusieurs
            // jours.
            SectionHeader(style.title,
                          subtitle: points.last.map { "Dernière mesure, le \($0.date.formatted(.dateTime.day().month(.wide)))" }) {
                HStack(spacing: 6) {
                    IconBadge(systemImage: style.systemImage, tint: style.tint, size: 22)
                    if let latest = points.last {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text(format(latest.value))
                                .font(HCType.metricSmall)
                                .monospacedDigit()
                            Text(style.unit)
                                .font(.caption)
                                .foregroundStyle(HCColor.secondaryText)
                        }
                    }
                }
                .fixedSize()
            }

            if points.isEmpty {
                Text("Aucune donnée sur cette période.")
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .frame(maxWidth: .infinity, minHeight: 60, alignment: .leading)
            } else {
                chart.frame(height: 170)
                    .accessibilityIdentifier(chartIdentifier)
                SeriesStatsStrip(values: points.map(\.value), unit: style.unit, precision: precision)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
        .hcCard()
    }

    /// L'aire dégradée du Mac est volontairement omise : à cette largeur, une
    /// courbe et sa moyenne mobile suffisent, l'aire n'ajoutait que du bruit.
    private var chart: some View {
        let smoothed = TrendsViewModel.movingAverage(points)
        return Chart {
            ForEach(points, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value(style.title, point.value))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(style.tint)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            ForEach(smoothed, id: \.date) { point in
                LineMark(x: .value("Date", point.date),
                         y: .value("Moyenne 7 j", point.value),
                         series: .value("Série", "Moyenne 7 j"))
                    .foregroundStyle(HCColor.secondaryText)
                    .lineStyle(StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
            }
        }
        .chartYScale(domain: .automatic(includesZero: false))
        .chartReadout(points: points.map { HoverPoint(date: $0.date, value: $0.value) }, tint: style.tint,
                      accessibilityTitle: style.title) { value in
            style.unit.isEmpty ? format(value) : "\(format(value)) \(style.unit)"
        }
    }
}
