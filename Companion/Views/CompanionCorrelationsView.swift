import SwiftUI
import Charts

/// Les blocs des Corrélations auxquels le défilement peut revenir après une
/// rotation ou un pli (`scrollMemory`) : l'en-tête, puis chaque question par
/// son rang. Le nombre de questions vient du view model, d'où une structure
/// plutôt qu'une énumération fermée.
struct CorrelationsBlock: CompanionScrollAnchor {
    let rawValue: String

    init?(rawValue: String) {
        guard rawValue == Self.header.rawValue || Self.index(in: rawValue) != nil else { return nil }
        self.rawValue = rawValue
    }

    private init(validated rawValue: String) {
        self.rawValue = rawValue
    }

    static let header = CorrelationsBlock(validated: "header")

    static func card(_ index: Int) -> CorrelationsBlock {
        CorrelationsBlock(validated: "card-\(index)")
    }

    private static func index(in rawValue: String) -> Int? {
        let suffix = rawValue.dropFirst(5)
        guard rawValue.hasPrefix("card-"), let index = Int(suffix), index >= 0,
              String(index) == suffix else { return nil }
        return index
    }

    /// Sur les Corrélations larges, les questions vont par deux : celle de
    /// droite se retrouve par sa rangée, que porte la question de gauche.
    func resolved(wide: Bool) -> CorrelationsBlock {
        guard wide, let index = Self.index(in: rawValue) else { return self }
        return .card(index - index % 2)
    }
}

/// Sous-écran « Corrélations » de l'Accueil. `CorrelationsViewModel` tourne
/// sur 180 jours fixes, exactement la fenêtre lue dans HealthKit : rien à
/// borner ici, contrairement aux Tendances. Le contenu est dans
/// `CorrelationsContent` ; cet écran porte le défilement, sa mémoire et les
/// rafraîchissements.
struct CompanionCorrelationsView: View {
    @ObservedObject var viewModel: CorrelationsViewModel

    var body: some View {
        ScrollView {
            CorrelationsContent(viewModel: viewModel)
                .hcScreen()
        }
        .scrollMemory(CorrelationsBlock.self, key: CompanionSceneStorage.scroll(.correlations),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
        .refreshable { try? viewModel.load() }
    }
}

/// Le contenu des Corrélations, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : une question par rangée. Large : deux par rangée, comme la
/// grille du Mac, les deux cartes d'une rangée à la même hauteur.
struct CorrelationsContent: View {
    @ObservedObject var viewModel: CorrelationsViewModel

    @Environment(\.isWideLayout) private var isWide

    private var rows: [[Int]] {
        let indices = Array(viewModel.cards.indices)
        guard isWide else { return indices.map { [$0] } }
        return stride(from: 0, to: indices.count, by: 2).map { Array(indices[$0..<min($0 + 2, indices.count)]) }
    }

    /// « +0,42 », « −0,14 » : le vrai signe moins, comme `BodyContent.signedKg`.
    static func signedR(_ r: Double) -> String {
        (r >= 0 ? "+" : "−") + abs(r).formatted(.number.precision(.fractionLength(2)))
    }

    /// La lecture du view model (partagé avec le Mac), avec le même signe
    /// moins que la jauge : « (r = -0,14) » devient « (r = −0,14) ».
    static func displayReading(_ reading: String) -> String {
        reading.replacingOccurrences(of: "r = -", with: "r = −")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                CompanionScreenHeader(section: .correlations)
                SectionHeader("Questions",
                              subtitle: "Sur vos \(CorrelationsViewModel.windowDays) derniers jours. La corrélation mesure un lien statistique, pas une cause : un r fort peut venir d'un facteur commun (saison, routine, maladie).")
            }
            .id(CorrelationsBlock.header)

            ForEach(rows, id: \.self) { row in
                HStack(alignment: .top, spacing: HCSpacing.lg) {
                    ForEach(row, id: \.self) { index in
                        CorrelationCardView(card: viewModel.cards[index])
                    }
                    // Une question seule sur la dernière rangée garde la
                    // largeur d'une colonne.
                    if isWide && row.count == 1 {
                        Color.clear.frame(maxWidth: .infinity, maxHeight: 0)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .id(CorrelationsBlock.card(row[0]))
            }
        }
        .scrollTargetLayout()
    }
}

/// Une question, sa lecture, le coefficient avec sa jauge de force, et le
/// nuage de points quand il y a assez de paires.
private struct CorrelationCardView: View {
    let card: CorrelationCard

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            VStack(alignment: .leading, spacing: HCSpacing.xs) {
                Text(card.question)
                    .font(.headline)
                    .fixedSize(horizontal: false, vertical: true)
                Text(CorrelationsContent.displayReading(card.reading))
                    .font(.callout)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let result = card.result {
                StrengthMeter(r: result.r)

                Chart(result.points, id: \.day) { point in
                    PointMark(x: .value(card.xLabel, point.x), y: .value(card.yLabel, point.y))
                        .foregroundStyle(StrengthMeter.color(for: result.r).opacity(0.55))
                        .symbolSize(24)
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .hcCard()
        .accessibilityElement(children: .contain)
    }
}

/// Le coefficient r, une jauge remplie à |r| et les paliers de force. La
/// couleur identifie la force, elle ne la juge pas : une corrélation forte
/// n'est ni bonne ni mauvaise — d'où les teintes du Mac (`StrengthMeter`) et
/// jamais les couleurs d'état.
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

    /// Les mêmes seuils que la couleur ; en dessous de 0,2 aucun palier
    /// n'est atteint et aucun libellé n'est mis en avant.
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
        HStack(alignment: .center, spacing: HCSpacing.lg) {
            Text("r = \(CorrelationsContent.signedR(r))")
                .font(HCType.metricSmall)
                .monospacedDigit()
                .foregroundStyle(tint)
                .fixedSize()
            VStack(spacing: HCSpacing.xs) {
                ScoreBar(score: min(abs(r), 1) * 100, height: 6, tint: tint)
                HStack(spacing: 0) {
                    ForEach(Array(["faible", "modérée", "forte"].enumerated()), id: \.offset) { index, label in
                        Text(label)
                            .font(.caption2.weight(index + 1 == level ? .semibold : .regular))
                            .foregroundStyle(index + 1 == level ? Color.primary : HCColor.secondaryText)
                            .frame(maxWidth: .infinity,
                                   alignment: index == 0 ? .leading : (index == 2 ? .trailing : .center))
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Coefficient r \(r.formatted(.number.precision(.fractionLength(2)))), corrélation \(CorrelationEngine.strengthLabel(r))")
    }
}
