import SwiftUI
import Charts

/// Les blocs du Sommeil auxquels le défilement peut revenir après une
/// rotation ou un pli (`scrollMemory`).
enum SleepBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, lastNight, history, averages

    /// Sur le Sommeil large, les moyennes partagent la rangée de la dernière
    /// nuit : c'est elle qu'on retrouve en tête.
    func resolved(wide: Bool) -> SleepBlock {
        wide && self == .averages ? .lastNight : self
    }
}

/// Onglet « Sommeil » : dernière nuit détaillée par phases, historique des
/// 14 dernières nuits et moyennes, calculés localement par `SleepViewModel`
/// (partagé avec le Mac). Le contenu est dans `SleepContent` ; cet écran
/// porte le défilement, sa mémoire et les rafraîchissements.
struct CompanionSleepView: View {
    @ObservedObject var viewModel: SleepViewModel

    var body: some View {
        ScrollView {
            SleepContent(viewModel: viewModel)
                .hcScreen()
        }
        .scrollMemory(SleepBlock.self, key: CompanionSceneStorage.scroll(.sleep),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
        .refreshable { try? viewModel.load() }
    }
}

/// Le contenu du Sommeil, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : une colonne — en-tête, dernière nuit, quatorze nuits, moyennes.
/// Large : la dernière nuit à côté de la colonne des moyennes (260 points),
/// puis les quatorze nuits sur toute la largeur.
struct SleepContent: View {
    @ObservedObject var viewModel: SleepViewModel

    @Environment(\.isWideLayout) private var isWide

    /// Les trois phases gardent leurs teintes du Mac (`SleepView`) : ce sont
    /// des identités de métrique, pas des jugements. Le profond a en plus une
    /// variante sombre : l'indigo du Mac disparaît sur un fond noir.
    static let deepColor = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.45, green: 0.43, blue: 0.95, alpha: 1)
            : UIColor(red: 0.22, green: 0.20, blue: 0.65, alpha: 1)
    })
    static let remColor = Color.purple
    static let coreColor = Color(red: 0.45, green: 0.62, blue: 0.95)

    private static let phaseColors: KeyValuePairs<String, Color> = [
        "Profond": deepColor,
        "REM": remColor,
        "Léger": coreColor
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            CompanionScreenHeader(section: .sleep, verdict: headline, tint: headlineTint,
                                  eyebrow: viewModel.lastNight.map { HCFormat.longDate($0.night) })
                .id(SleepBlock.header)

            if isWide {
                HStack(alignment: .top, spacing: HCSpacing.lg) {
                    lastNightSection
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    if !viewModel.nights.isEmpty {
                        averagesSection
                            .frame(width: HCLayout.sideColumnWidth)
                    }
                }
                .id(SleepBlock.lastNight)
                historySection.id(SleepBlock.history)
            } else {
                lastNightSection.id(SleepBlock.lastNight)
                historySection.id(SleepBlock.history)
                averagesSection.id(SleepBlock.averages)
            }
        }
        .scrollTargetLayout()
    }

    // MARK: - En-tête : le verdict de la nuit

    /// La phrase du Mac : le qualificatif vient des seuils de l'anneau
    /// (70 / 50), la durée et le score suivent. Sans nuit, pas de verdict :
    /// le nom de la section en tient lieu, l'état vide dit le reste.
    private var headline: String? {
        guard let night = viewModel.lastNight else { return nil }
        let verdict: String
        switch HCState(score: night.score) {
        case .good: verdict = "Bonne nuit"
        case .caution: verdict = "Nuit moyenne"
        case .alert, .neutral: verdict = "Nuit courte ou agitée"
        }
        return "\(verdict) : \(Self.formatHours(night.asleepHours)) de sommeil, score \(Int(night.score.rounded()))."
    }

    private var headlineTint: Color? {
        viewModel.lastNight.map { HCState(score: $0.score).color }
    }

    // MARK: - Sections

    @ViewBuilder
    private var lastNightSection: some View {
        if let night = viewModel.lastNight {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Dernière nuit")
                SleepHeroCard(night: night)
            }
        } else {
            EmptyState(title: "Aucune nuit enregistrée",
                       message: "Portez votre montre la nuit : les phases de sommeil viennent de Santé.",
                       systemImage: "moon.zzz")
        }
    }

    @ViewBuilder
    private var historySection: some View {
        if !viewModel.nights.isEmpty {
            ChartCard("14 dernières nuits",
                      subtitle: "Profond, REM et léger empilés ; la cible est \(Int(SleepScoreEngine.targetHours)) h.") {
                Chart {
                    ForEach(viewModel.nights, id: \.night) { night in
                        BarMark(x: .value("Nuit", night.night, unit: .day), y: .value("Heures", night.deepHours))
                            .foregroundStyle(by: .value("Phase", "Profond"))
                        BarMark(x: .value("Nuit", night.night, unit: .day), y: .value("Heures", night.remHours))
                            .foregroundStyle(by: .value("Phase", "REM"))
                        BarMark(x: .value("Nuit", night.night, unit: .day), y: .value("Heures", night.coreHours))
                            .foregroundStyle(by: .value("Phase", "Léger"))
                    }
                    RuleMark(y: .value("Cible", SleepScoreEngine.targetHours))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
                        .foregroundStyle(.secondary)
                        // En haut à gauche : à droite, l'étiquette déborde de la
                        // carte d'un iPhone, au-delà des graduations.
                        .annotation(position: .top, alignment: .leading) {
                            Text("Cible 8 h").font(.caption2).foregroundStyle(.secondary)
                        }
                }
                .chartForegroundStyleScale(Self.phaseColors)
                // La lecture donne le total dormi, pas la phase sous le doigt :
                // c'est la question qu'on se pose devant ce graphique.
                .chartReadout(points: viewModel.nights.map { HoverPoint(date: $0.night, value: $0.asleepHours) },
                              tint: MetricStyle.sleep.tint, format: Self.formatHours)
            }
        }
    }

    @ViewBuilder
    private var averagesSection: some View {
        if !viewModel.nights.isEmpty {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Moyennes", subtitle: "Sur les \(viewModel.nights.count) dernières nuits mesurées.")
                VStack(spacing: HCSpacing.md) {
                    ForEach(Array(averageTiles.enumerated()), id: \.offset) { index, tile in
                        if index > 0 { Divider() }
                        StatTile(style: tile.style, value: tile.value, layout: .compact)
                    }
                }
                .hcCard()
            }
        }
    }

    /// Les moyennes présentes, dans l'ordre du Mac. La durée a son propre
    /// style : « h/nuit » après « 7 h 42 » répéterait l'unité.
    private var averageTiles: [(style: MetricStyle, value: String)] {
        var tiles: [(style: MetricStyle, value: String)] = []
        if let hours = viewModel.averageHours {
            tiles.append((MetricStyle(title: "Durée", unit: "", systemImage: MetricStyle.sleep.systemImage,
                                      tint: MetricStyle.sleep.tint), Self.formatHours(hours)))
        }
        if let score = viewModel.averageScore {
            tiles.append((MetricStyle(title: "Score moyen", unit: "/100", systemImage: "gauge.with.needle", tint: .indigo),
                          score.formatted(.number.precision(.fractionLength(0)))))
        }
        if let deep = viewModel.averageDeepShare {
            tiles.append((MetricStyle(title: "Sommeil profond", unit: "", systemImage: "moon.fill", tint: Self.deepColor),
                          deep.formatted(.percent.precision(.fractionLength(0)))))
        }
        if let rem = viewModel.averageRemShare {
            tiles.append((MetricStyle(title: "Sommeil REM", unit: "", systemImage: "sparkles", tint: Self.remColor),
                          rem.formatted(.percent.precision(.fractionLength(0)))))
        }
        return tiles
    }

    /// « 7 h 42 »
    static func formatHours(_ hours: Double) -> String {
        let totalMinutes = Int((hours * 60).rounded())
        return "\(totalMinutes / 60) h \(String(format: "%02d", totalMinutes % 60))"
    }
}

/// La carte héros du sommeil sur iPhone : l'anneau et quatre faits, puis la
/// répartition des phases sur toute la largeur. Les faits vont à côté de
/// l'anneau quand la carte le permet, dessous sinon.
private struct SleepHeroCard: View {
    let night: NightSummary

    private var tint: Color { HCState(score: night.score).color }

    private var segments: [PhaseSegment] {
        [
            PhaseSegment(label: "Profond", value: night.deepHours, color: SleepContent.deepColor,
                         valueText: SleepContent.formatHours(night.deepHours)),
            PhaseSegment(label: "REM", value: night.remHours, color: SleepContent.remColor,
                         valueText: SleepContent.formatHours(night.remHours)),
            PhaseSegment(label: "Léger", value: night.coreHours, color: SleepContent.coreColor,
                         valueText: SleepContent.formatHours(night.coreHours))
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: HCSpacing.xl) {
                    ring
                    facts
                }
                VStack(alignment: .leading, spacing: HCSpacing.lg) {
                    ring
                    facts
                }
            }
            PhaseBar(segments: segments)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcHeroCard(tint: tint, padding: HCSpacing.lg)
    }

    private var ring: some View {
        VStack(spacing: HCSpacing.sm) {
            ScoreRing(score: night.score, size: .medium)
            Text("Score de sommeil")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
        }
    }

    /// Deux par deux : quatre côte à côte ne tiennent pas sur un iPhone.
    /// Les parts sont rapportées au sommeil total, comme dans le score
    /// (profond ≥ 15 %, REM ≥ 20 %).
    private var facts: some View {
        Grid(alignment: .leading, horizontalSpacing: HCSpacing.xl, verticalSpacing: HCSpacing.md) {
            GridRow {
                fact("Durée totale", SleepContent.formatHours(night.asleepHours))
                fact("Réveils", "\(night.awakeCount)")
            }
            GridRow {
                fact("Profond", share(night.deepHours))
                fact("REM", share(night.remHours))
            }
        }
    }

    private func share(_ hours: Double) -> String {
        guard night.asleepHours > 0 else { return "—" }
        return (hours / night.asleepHours).formatted(.percent.precision(.fractionLength(0)))
    }

    private func fact(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).hcEyebrow()
            Text(value).font(HCType.metricSmall).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }
}
