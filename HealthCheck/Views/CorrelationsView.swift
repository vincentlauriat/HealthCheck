import SwiftUI
import Charts

/// Les corrélations : une mise en garde en guise de verdict, puis une carte
/// par question avec le coefficient, sa force et le nuage de points.
struct CorrelationsView: View {
    @ObservedObject var viewModel: CorrelationsViewModel

    private let columns = [GridItem(.adaptive(minimum: 440), spacing: HCSpacing.lg)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                ScreenHeader(
                    eyebrow: "Corrélations · \(CorrelationsViewModel.windowDays) derniers jours",
                    title: "La corrélation mesure un lien statistique, pas une cause.",
                    tint: HCColor.brand
                )

                VStack(alignment: .leading, spacing: HCSpacing.md) {
                    SectionHeader("Questions",
                                  subtitle: "Sur vos \(CorrelationsViewModel.windowDays) derniers jours. Un r fort peut venir d'un facteur commun (saison, routine, maladie).")
                    LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.lg) {
                        ForEach(viewModel.cards, id: \.question) { card in
                            CorrelationCardView(card: card)
                        }
                    }
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }
}

/// Une question, sa lecture, le coefficient avec sa jauge de force, et le
/// nuage de points quand il y a assez de paires.
private struct CorrelationCardView: View {
    let card: CorrelationCard

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            HStack(alignment: .top, spacing: HCSpacing.lg) {
                VStack(alignment: .leading, spacing: HCSpacing.xs) {
                    Text(card.question)
                        .font(HCType.sectionTitle)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(card.reading)
                        .font(.callout)
                        .foregroundStyle(HCColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let result = card.result {
                    StrengthMeter(r: result.r)
                        .frame(width: 150)
                }
            }

            if let result = card.result {
                Chart(result.points, id: \.day) { point in
                    PointMark(x: .value(card.xLabel, point.x), y: .value(card.yLabel, point.y))
                        .foregroundStyle(StrengthMeter.color(for: result.r).opacity(0.55))
                        .symbolSize(30)
                }
                .chartXAxisLabel(card.xLabel)
                .chartYAxisLabel(card.yLabel)
                .chartXScale(domain: .automatic(includesZero: false))
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 170)
                // Un seul élément pour VoiceOver : la force du lien est lue
                // juste au-dessus (r), les points un à un n'apprendraient
                // rien de plus et ralentissaient tout l'écran.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ChartSummary.scatterLabel(pointCount: result.points.count,
                                                              xLabel: card.xLabel, yLabel: card.yLabel))
            }
        }
        .hcCard()
    }
}

/// Le coefficient r et une jauge 0…1 remplie à |r|, avec les paliers de
/// force en dessous. La couleur identifie la force, elle ne la juge pas :
/// une corrélation forte n'est ni bonne ni mauvaise.
private struct StrengthMeter: View {
    let r: Double

    static func color(for r: Double) -> Color {
        switch abs(r) {
        case 0.6...: return HCColor.Metric.purple
        case 0.4..<0.6: return HCColor.Metric.blue
        case 0.2..<0.4: return HCColor.brand
        default: return HCColor.secondaryText
        }
    }

    /// Les mêmes seuils que la couleur ; en dessous de 0,2 aucun palier n'est
    /// atteint et aucun libellé n'est mis en avant.
    private var level: Int {
        switch abs(r) {
        case 0.6...: return 3
        case 0.4..<0.6: return 2
        case 0.2..<0.4: return 1
        default: return 0
        }
    }

    private var tint: Color { Self.color(for: r) }

    var body: some View {
        VStack(alignment: .trailing, spacing: HCSpacing.xs) {
            Text("r = \(r.formatted(.number.sign(strategy: .always()).precision(.fractionLength(2))))")
                .font(HCType.metricSmall)
                .monospacedDigit()
                .foregroundStyle(tint)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(HCColor.insetFill)
                    Capsule()
                        .fill(tint)
                        .frame(width: max(geo.size.width * min(abs(r), 1), abs(r) > 0 ? 6 : 0))
                }
            }
            .frame(height: 6)
            HStack(spacing: 0) {
                ForEach(Array(["faible", "modérée", "forte"].enumerated()), id: \.offset) { index, label in
                    Text(label)
                        .font(.caption2.weight(index + 1 == level ? .semibold : .regular))
                        .foregroundStyle(index + 1 == level ? Color.primary : HCColor.secondaryText)
                        .frame(maxWidth: .infinity, alignment: index == 0 ? .leading : (index == 2 ? .trailing : .center))
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coefficient r \(r.formatted(.number.precision(.fractionLength(2))))")
    }
}
