import SwiftUI

/// « Aujourd'hui » : cinq tuiles compactes, chacune avec ses sept derniers
/// jours en sparkline. Même composition que la colonne de l'accueil du Mac.
struct HomeTodayColumn: View {
    let today: PeriodSummary
    let recentDays: [DaySummary]

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Aujourd'hui", subtitle: "Et les 7 derniers jours en filigrane.")
            VStack(spacing: HCSpacing.md) {
                StatTile(style: .steps,
                         value: today.steps.formatted(.number.precision(.fractionLength(0))),
                         sparkline: series(\.steps), layout: .compact)
                Divider()
                StatTile(style: .distance,
                         value: today.distanceKm.formatted(.number.precision(.fractionLength(0...1))),
                         sparkline: series(\.distanceKm), layout: .compact)
                Divider()
                StatTile(style: .activeEnergy,
                         value: today.activeEnergyKcal.formatted(.number.precision(.fractionLength(0))),
                         sparkline: series(\.activeEnergyKcal), layout: .compact)
                Divider()
                StatTile(style: .exercise,
                         value: today.exerciseMinutes.formatted(.number.precision(.fractionLength(0))),
                         sparkline: series(\.exerciseMinutes), layout: .compact)
                Divider()
                StatTile(style: .restingHeartRate,
                         value: today.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—",
                         sparkline: restingHeartRateSeries, layout: .compact)
            }
            .hcCard()
        }
    }

    /// Pas de courbe plate à zéro : sept jours vides ne sont pas une tendance.
    private func series(_ keyPath: KeyPath<PeriodSummary, Double>) -> [Double]? {
        let values = recentDays.map { $0.summary[keyPath: keyPath] }
        return values.contains { $0 > 0 } ? values : nil
    }

    /// La FC repos n'est pas mesurée chaque jour : la sparkline ne garde que
    /// les jours où elle l'a été, plutôt que de dessiner des zéros.
    private var restingHeartRateSeries: [Double]? {
        let values = recentDays.compactMap(\.summary.restingHeartRate)
        return values.count > 1 ? values : nil
    }
}

/// « Cette semaine » : les mêmes métriques, avec leur variation par rapport
/// à la même portion écoulée de la semaine précédente.
///
/// Tuiles compactes et non les tuiles de grille du Mac : à moins de
/// 180 points de large, « 52 000 » et son badge ne tiennent plus sur une
/// ligne et le chiffre se coupe en deux. Étroit : une carte, une ligne par
/// métrique ; large : une grille de lignes encartées.
struct HomeWeekGrid: View {
    let thisWeek: PeriodSummary
    let lastWeek: PeriodSummary?

    @Environment(\.isWideLayout) private var isWide

    private let columns = [GridItem(.adaptive(minimum: 240), spacing: HCSpacing.md)]

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Cette semaine",
                          subtitle: lastWeek != nil
                              ? "Comparée à la même portion écoulée de la semaine dernière."
                              : nil)
            if isWide {
                LazyVGrid(columns: columns, alignment: .leading, spacing: HCSpacing.md) {
                    ForEach(tiles.indices, id: \.self) { index in
                        tiles[index].hcCard(padding: HCSpacing.md)
                    }
                }
            } else {
                VStack(spacing: HCSpacing.md) {
                    ForEach(tiles.indices, id: \.self) { index in
                        if index > 0 { Divider() }
                        tiles[index]
                    }
                }
                .hcCard()
            }
        }
    }

    private var tiles: [StatTile] {
        [
            StatTile(style: .steps,
                     value: thisWeek.steps.formatted(.number.precision(.fractionLength(0))),
                     delta: relativeDelta(thisWeek.steps, lastWeek?.steps), layout: .compact),
            StatTile(style: .distance,
                     value: thisWeek.distanceKm.formatted(.number.precision(.fractionLength(0...1))),
                     delta: relativeDelta(thisWeek.distanceKm, lastWeek?.distanceKm), layout: .compact),
            StatTile(style: .activeEnergy,
                     value: thisWeek.activeEnergyKcal.formatted(.number.precision(.fractionLength(0))),
                     delta: relativeDelta(thisWeek.activeEnergyKcal, lastWeek?.activeEnergyKcal), layout: .compact),
            StatTile(style: .exercise,
                     value: thisWeek.exerciseMinutes.formatted(.number.precision(.fractionLength(0))),
                     delta: relativeDelta(thisWeek.exerciseMinutes, lastWeek?.exerciseMinutes), layout: .compact),
            StatTile(style: .restingHeartRate,
                     value: thisWeek.restingHeartRate.map { $0.formatted(.number.precision(.fractionLength(0))) } ?? "—",
                     layout: .compact)
        ]
    }

    private func relativeDelta(_ current: Double, _ previous: Double?) -> Double? {
        guard let previous, previous > 0 else { return nil }
        return (current - previous) / previous
    }
}

/// VO₂max : le verdict de tendance, la moyenne et son écart, et l'alerte de
/// stagnation le cas échéant.
struct HomeVO2Card: View {
    let trend: VO2MaxTrend
    let alert: LoadAlert?

    /// Une hausse est bonne, une baisse appelle la vigilance ; stable n'est
    /// pas un jugement et garde la teinte de l'app.
    private var verdictTint: Color {
        switch trend.verdict {
        case .rising: return HCColor.good
        case .stable: return HCColor.brand
        case .declining: return HCColor.caution
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("VO₂max")
            VStack(alignment: .leading, spacing: HCSpacing.sm) {
                HStack(spacing: HCSpacing.sm) {
                    IconBadge(systemImage: "lungs.fill", tint: verdictTint)
                    Text(verdictLabel)
                        .font(.callout.weight(.semibold))
                }
                Text("Moyenne 30 jours : \(trend.recentAverage.formatted(.number.precision(.fractionLength(1)))) mL/min·kg (\(trend.delta >= 0 ? "+" : "")\(trend.delta.formatted(.number.precision(.fractionLength(1)))) vs. les 90 jours précédents)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    // « mL/min·kg » se lit caractère par caractère sans ceci.
                    .accessibilityLabel(detailAccessibilityLabel)
                if let alert {
                    InlineAlert(alert)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .hcCard()
        }
    }

    private var verdictLabel: String {
        switch trend.verdict {
        case .rising: return "VO2max : en hausse"
        case .stable: return "VO2max : stable"
        case .declining: return "VO2max : en baisse"
        }
    }

    private var detailAccessibilityLabel: String {
        let average = trend.recentAverage.formatted(.number.precision(.fractionLength(1)))
        let delta = abs(trend.delta).formatted(.number.precision(.fractionLength(1)))
        let direction = trend.delta >= 0 ? "en hausse de" : "en baisse de"
        return "moyenne sur 30 jours, \(average) millilitres par minute et par kilo, \(direction) \(delta) par rapport aux 90 jours précédents"
    }
}

/// Ligne de navigation vers un sous-écran (Tendances, Corrélations) : au delà
/// de cinq onglets, iOS empilerait le reste derrière un menu « Plus ».
struct HomeLinkRow<Destination: View>: View {
    let title: String
    let systemImage: String
    @ViewBuilder let destination: () -> Destination

    var body: some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: HCSpacing.md) {
                IconBadge(systemImage: systemImage, tint: HCColor.brand)
                Text(title).font(.callout)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
            .hcCard(padding: HCSpacing.md)
        }
        .buttonStyle(.plain)
    }
}
