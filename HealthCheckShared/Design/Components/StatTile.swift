import SwiftUI
import Charts

/// Tuile de métrique : pastille d'icône, libellé en eyebrow, valeur en
/// grand, et au choix un badge de variation et une sparkline.
///
/// `.regular` est la tuile de grille ; `.compact` la ligne d'une colonne
/// étroite (la colonne « Aujourd'hui » de l'accueil).
struct StatTile: View {
    enum Layout { case regular, compact }

    let style: MetricStyle
    let value: String
    var delta: Double? = nil
    var sparkline: [Double]? = nil
    var layout: Layout = .regular
    var help: String? = nil

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            switch layout {
            case .regular: regular
            case .compact: compact
            }
        }
        .help(help ?? "")
    }

    private var regular: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            HStack(spacing: HCSpacing.sm) {
                IconBadge(systemImage: style.systemImage, tint: style.tint)
                Text(style.title).hcEyebrow()
#if os(macOS)
                    .lineLimit(1)
#else
                    // Deux lignes plutôt qu'un libellé coupé, dès que le
                    // texte grossit.
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
#endif
                Spacer(minLength: 0)
            }
            // Le badge vit sur la ligne de la valeur, pas dans l'en-tête : à
            // côté d'un libellé long il n'y avait plus la place et « 100 % »
            // passait sur deux lignes.
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(HCType.metric).monospacedDigit()
                if !style.unit.isEmpty {
                    Text(style.unit).font(.subheadline).foregroundStyle(HCColor.secondaryText)
                }
                Spacer(minLength: HCSpacing.sm)
                if let delta { DeltaBadge(delta: delta).fixedSize() }
            }
            if let sparkline, sparkline.count > 1 {
                Sparkline(values: sparkline, tint: style.tint)
                    .frame(height: 30)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard(padding: 14)
    }

    private var compact: some View {
        HStack(spacing: HCSpacing.md) {
            IconBadge(systemImage: style.systemImage, tint: style.tint)
            VStack(alignment: .leading, spacing: 1) {
                // « CALORIES ACTIVES » ne tient pas sur une ligne dans la
                // colonne de 260 points de l'iPhone, même réduit de 15 % : il
                // passe sur deux lignes plutôt que d'être tronqué. Le Mac
                // garde une seule ligne.
                Text(style.title).hcEyebrow()
#if os(macOS)
                    .lineLimit(1)
#else
                    // Aux tailles d'accessibilité, autant de lignes qu'il faut.
                    .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
#endif
                HStack(alignment: .firstTextBaseline, spacing: 3) {
                    Text(value).font(HCType.metricSmall).monospacedDigit()
                    if !style.unit.isEmpty {
                        Text(style.unit).font(.caption).foregroundStyle(HCColor.secondaryText)
                    }
                }
            }
            Spacer(minLength: HCSpacing.sm)
            if let sparkline, sparkline.count > 1 {
                Sparkline(values: sparkline, tint: style.tint)
                    .frame(width: 76, height: 26)
            }
            if let delta { DeltaBadge(delta: delta) }
        }
    }
}

/// Courbe miniature sans axes : une tendance, pas une mesure. Le dernier
/// point est marqué pour qu'on sache où « aujourd'hui » se trouve.
struct Sparkline: View {
    let values: [Double]
    let tint: Color

    private var domain: ClosedRange<Double> {
        guard let min = values.min(), let max = values.max() else { return 0...1 }
        if max == min { return (min - 1)...(max + 1) }
        let pad = (max - min) * 0.15
        return (min - pad)...(max + pad)
    }

    var body: some View {
        let points = Array(values.enumerated())
        let floor = domain.lowerBound
        Chart(points, id: \.offset) { index, value in
            AreaMark(x: .value("Jour", index), yStart: .value("Plancher", floor), yEnd: .value("Valeur", value))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(LinearGradient(colors: [tint.opacity(0.28), tint.opacity(0.0)],
                                                startPoint: .top, endPoint: .bottom))
            LineMark(x: .value("Jour", index), y: .value("Valeur", value))
                .interpolationMethod(.catmullRom)
                .foregroundStyle(tint)
                .lineStyle(StrokeStyle(lineWidth: 1.5, lineCap: .round))
            if index == values.count - 1 {
                PointMark(x: .value("Jour", index), y: .value("Valeur", value))
                    .foregroundStyle(tint)
                    .symbolSize(22)
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: domain)
        .chartXScale(domain: 0...max(values.count - 1, 1))
        .chartPlotStyle { $0.background(.clear) }
        .accessibilityHidden(true)
    }
}

/// Badge « ▲ 12 % » / « ▼ 8 % » comparant à la période de référence.
struct DeltaBadge: View {
    let delta: Double
    /// Pour un poids ou une FC repos, monter n'est pas une bonne nouvelle.
    var higherIsBetter = true

    private var isUp: Bool { delta >= 0 }
    private var state: HCState {
        abs(delta) < 0.005 ? .neutral : ((isUp == higherIsBetter) ? .good : .caution)
    }

    var body: some View {
        Label(
            abs(delta).formatted(.percent.precision(.fractionLength(0))),
            systemImage: isUp ? "arrow.up.right" : "arrow.down.right"
        )
        .font(.caption.weight(.semibold))
        .monospacedDigit()
        .foregroundStyle(state.color)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(state.color.opacity(0.12), in: Capsule())
        .help("Par rapport à la semaine précédente")
    }
}

#Preview("Tuiles") {
    VStack(spacing: 12) {
        HStack(spacing: 12) {
            StatTile(style: .steps, value: "8 412", delta: 0.12, sparkline: [5200, 7800, 6100, 9400, 8800, 4300, 8412])
            StatTile(style: .restingHeartRate, value: "52", delta: -0.04, sparkline: [54, 53, 55, 52, 51, 53, 52])
        }
        VStack(spacing: 10) {
            StatTile(style: .distance, value: "6,4", sparkline: [3, 5, 4, 8, 6, 2, 6.4], layout: .compact)
            StatTile(style: .activeEnergy, value: "512", sparkline: [300, 480, 390, 620, 540, 210, 512], layout: .compact)
        }
        .hcCard()
    }
    .padding()
    .frame(width: 520)
}
