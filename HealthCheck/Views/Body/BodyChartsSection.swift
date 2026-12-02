import SwiftUI
import Charts

/// L'historique du corps : la répartition du poids (Sankey) et la courbe
/// poids / masse maigre côte à côte, puis le taux de graisse. Le sélecteur
/// de période commande les deux graphiques.
struct BodyChartsSection: View {
    @ObservedObject var viewModel: BodyViewModel
    @Binding var period: TrendPeriod

    private static let periods: [TrendPeriod] = [.oneWeek, .oneMonth, .threeMonths, .sixMonths, .oneYear, .all]

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Historique", subtitle: "Une variation de 2 kg doit se voir : l'axe est resserré sur la zone utile.") {
                Picker("Période", selection: $period) {
                    ForEach(Self.periods, id: \.self) { period in
                        Text(period.label).tag(period)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
            }

            HStack(alignment: .top, spacing: HCSpacing.lg) {
                if let sankey = viewModel.weightSankey {
                    sankeyCard(sankey)
                        .frame(maxWidth: .infinity)
                }
                compositionChart
                    .frame(maxWidth: .infinity)
            }

            fatShareChart
        }
    }

    // MARK: - Sankey

    private func sankeyCard(_ sankey: WeightSankey) -> some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Répartition du poids", subtitle: "À la dernière pesée.")
            WeightSankeyView(sankey: sankey)
                .frame(height: 240)
            if let water = viewModel.latestHydration {
                Label {
                    Text("Eau corporelle : \(water.formatted(.number.precision(.fractionLength(1)))) kg (\((water / sankey.totalKg).formatted(.percent.precision(.fractionLength(0))))) — transversale : contenue dans le muscle et les organes, elle ne s'additionne pas aux compartiments ci-dessus.")
                } icon: {
                    Image(systemName: "drop.fill").foregroundStyle(HCColor.Metric.blue)
                }
                .font(.caption)
                .foregroundStyle(HCColor.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .hcCard()
    }

    // MARK: - Poids et masse maigre

    /// Courbe du poids total et courbe de la masse maigre, bande de graisse
    /// entre les deux. Pas d'empilement depuis 0 : l'axe est resserré sur la
    /// zone utile (une variation de 2 kg doit se voir).
    private var compositionChart: some View {
        ChartCard("Poids et masse maigre", subtitle: "La bande entre les deux courbes est la graisse.") {
            HStack(spacing: HCSpacing.lg) {
                legendDot(color: BodyView.fatColor, text: "Poids total")
                legendDot(color: BodyView.leanColor, text: "Masse maigre")
            }
        } content: {
            Chart {
                ForEach(composedPoints, id: \.day) { point in
                    AreaMark(
                        x: .value("Date", point.day),
                        yStart: .value("Maigre", point.lean),
                        yEnd: .value("Poids", point.lean + point.fat)
                    )
                    .foregroundStyle(BodyView.fatColor.opacity(0.28))
                    .interpolationMethod(.monotone)

                    LineMark(
                        x: .value("Date", point.day),
                        y: .value("kg", point.lean + point.fat),
                        series: .value("Série", "Poids")
                    )
                    .foregroundStyle(BodyView.fatColor)
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2))

                    LineMark(
                        x: .value("Date", point.day),
                        y: .value("kg", point.lean),
                        series: .value("Série", "Maigre")
                    )
                    .foregroundStyle(BodyView.leanColor)
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2))
                }
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartHoverReadout(points: composedPoints.map { HoverPoint(date: $0.day, value: $0.lean + $0.fat) },
                               tint: BodyView.fatColor, accessibilityTitle: "Poids total, masse maigre et masse grasse") { value in
                value.formatted(.number.precision(.fractionLength(1))) + " kg"
            }
        }
    }

    private var composedPoints: [(day: Date, lean: Double, fat: Double)] {
        viewModel.snapshots.compactMap { snapshot in
            guard let lean = snapshot.leanMass, let fat = snapshot.fatMass else { return nil }
            return (snapshot.day, lean, fat)
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(text).font(.caption).foregroundStyle(HCColor.secondaryText)
        }
    }

    // MARK: - Taux de graisse

    private var fatShareChart: some View {
        let points = viewModel.snapshots.compactMap { snapshot in
            snapshot.fatShare.map { HoverPoint(date: snapshot.day, value: $0 * 100) }
        }
        return ChartCard("Taux de graisse", subtitle: "Part de la masse grasse dans le poids, en pourcentage.") {
            Chart(points, id: \.date) { point in
                LineMark(x: .value("Date", point.date), y: .value("%", point.value))
                    .foregroundStyle(BodyView.fatColor)
                    .interpolationMethod(.monotone)
                    .lineStyle(StrokeStyle(lineWidth: 2))
            }
            .chartYScale(domain: .automatic(includesZero: false))
            .chartHoverReadout(points: points, tint: BodyView.fatColor, accessibilityTitle: "Taux de graisse") { value in
                value.formatted(.number.precision(.fractionLength(1))) + " %"
            }
        }
    }
}
