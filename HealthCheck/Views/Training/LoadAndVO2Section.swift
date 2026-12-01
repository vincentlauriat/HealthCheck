import SwiftUI

/// Charge et VO₂max côte à côte : deux signaux de même nature — ce que le
/// corps encaisse, ce qu'il en fait — lus d'un même regard.
struct LoadAndVO2Section: View {
    let assessment: LoadAssessment?
    let vo2Status: VO2MaxStatus?

    var body: some View {
        if assessment != nil || vo2Status?.trend != nil {
            HStack(alignment: .top, spacing: HCSpacing.lg) {
                if let assessment {
                    LoadCard(assessment: assessment)
                        .frame(maxWidth: .infinity)
                }
                if let vo2Status, let trend = vo2Status.trend {
                    VO2MaxCard(trend: trend, alert: vo2Status.alert)
                        .frame(maxWidth: .infinity)
                }
            }
        }
    }
}

/// Charge aiguë, chronique et leur ratio, puis les alertes du moniteur.
struct LoadCard: View {
    let assessment: LoadAssessment

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            SectionHeader("Charge")
            HStack(alignment: .top, spacing: HCSpacing.lg) {
                StatTile(style: .acuteLoad,
                         value: assessment.acuteKm.formatted(.number.precision(.fractionLength(1))),
                         layout: .compact)
                    .frame(maxWidth: .infinity, alignment: .leading)
                StatTile(style: .chronicLoad,
                         value: assessment.chronicWeeklyKm.formatted(.number.precision(.fractionLength(1))),
                         layout: .compact)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let acwr = assessment.acwr {
                    StatTile(style: .loadRatio,
                             value: acwr.formatted(.number.precision(.fractionLength(2))),
                             layout: .compact)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if !assessment.alerts.isEmpty {
                VStack(alignment: .leading, spacing: HCSpacing.sm) {
                    // L'alerte d'effondrement tient sur deux phrases —
                    // deux cibles chiffrées et la sortie de secours —
                    // là où les autres en font une : `InlineAlert` s'enroule,
                    // jamais ne tronque.
                    ForEach(Array(assessment.alerts.enumerated()), id: \.offset) { _, alert in
                        InlineAlert(alert)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
    }
}

/// La VO₂max lue comme un signal d'entraînement : tendance sur 30 jours
/// contre les 90 précédents, et l'alerte éventuelle.
struct VO2MaxCard: View {
    let trend: VO2MaxTrend
    let alert: LoadAlert?

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            SectionHeader("VO₂max")
            VStack(alignment: .leading, spacing: 2) {
                Text(verdictLabel).font(.callout.weight(.semibold))
                Text("Moyenne 30 jours : \(trend.recentAverage.formatted(.number.precision(.fractionLength(1)))) mL/min·kg (\(trend.delta >= 0 ? "+" : "")\(trend.delta.formatted(.number.precision(.fractionLength(1)))) vs. les 90 jours précédents)")
                    .font(.caption)
                    .foregroundStyle(HCColor.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let alert {
                InlineAlert(alert)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
    }

    private var verdictLabel: String {
        switch trend.verdict {
        case .rising: return "VO2max : en hausse"
        case .stable: return "VO2max : stable"
        case .declining: return "VO2max : en baisse"
        }
    }
}

#if DEBUG
#Preview("Charge et VO₂max") {
    LoadAndVO2Section(
        assessment: LoadAssessment(acuteKm: 38.4, chronicWeeklyKm: 31.2, acwr: 1.23, alerts: [
            LoadAlert(severity: .warning, message: "Semaine à 125 % de la cible du plan : l'excès d'aujourd'hui se paie dans trois semaines, revenez à la consigne."),
            LoadAlert(severity: .info, message: "Forme basse ce matin : séance clé à décaler si les jambes ne suivent pas.")
        ]),
        vo2Status: VO2MaxStatus(trend: VO2MaxTrend(recentAverage: 47.8, priorAverage: 46.9, delta: 0.9, verdict: .rising),
                                alert: nil))
    .padding()
    .frame(width: 960)
}
#endif
