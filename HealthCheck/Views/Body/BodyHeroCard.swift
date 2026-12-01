import SwiftUI

/// La carte héros de l'écran Corps : le poids en grand avec ses variations,
/// la répartition maigre / graisse, le verdict de tendance et, s'il y a
/// lieu, l'alerte de sécurité sur la vitesse de variation.
struct BodyHeroCard: View {
    let latest: BodySnapshot
    @ObservedObject var viewModel: BodyViewModel
    let tint: Color

    var body: some View {
        HStack(alignment: .top, spacing: HCSpacing.xxl) {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(latest.weight.formatted(.number.precision(.fractionLength(1))))
                        .font(HCType.display)
                        .monospacedDigit()
                    Text("kg").font(.title3).foregroundStyle(HCColor.secondaryText)
                }
                VStack(alignment: .leading, spacing: HCSpacing.xs) {
                    deltaLine(viewModel.weightDelta30d, label: "sur 30 jours")
                    deltaLine(viewModel.weightDelta1y, label: "sur 1 an")
                }
            }
            .frame(width: 200, alignment: .leading)

            VStack(alignment: .leading, spacing: HCSpacing.lg) {
                if let fatMass = latest.fatMass, let leanMass = latest.leanMass {
                    PhaseBar(segments: [
                        PhaseSegment(label: "Maigre", value: leanMass, color: BodyView.leanColor,
                                     valueText: formatKg(leanMass)),
                        PhaseSegment(label: "Graisse", value: fatMass, color: BodyView.fatColor,
                                     valueText: "\(formatKg(fatMass)) (\((fatMass / latest.weight).formatted(.percent.precision(.fractionLength(1)))))")
                    ])
                }
                if let trend = viewModel.weightTrend {
                    HStack(alignment: .firstTextBaseline, spacing: HCSpacing.sm) {
                        Text(BodyView.trendLabel(trend.direction))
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
        }
        .hcHeroCard(tint: tint)
    }

    /// Pour un poids, monter n'est pas une bonne nouvelle : la hausse prend
    /// la couleur d'alerte, la baisse celle du bon.
    @ViewBuilder
    private func deltaLine(_ delta: Double?, label: String) -> some View {
        if let delta {
            HStack(spacing: 4) {
                Image(systemName: delta >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.caption2.weight(.bold))
                Text(BodyView.signedKg(delta))
                    .font(.caption.weight(.semibold))
                    .monospacedDigit()
                Text(label).font(.caption).foregroundStyle(HCColor.secondaryText)
            }
            .foregroundStyle(delta > 0 ? HCColor.alert : HCColor.good)
        }
    }

    private func formatKg(_ value: Double) -> String {
        "\(value.formatted(.number.precision(.fractionLength(1)))) kg"
    }
}
