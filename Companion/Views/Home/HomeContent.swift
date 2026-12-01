import SwiftUI

/// Les blocs de l'Accueil auxquels le défilement peut revenir après une
/// rotation ou un pli (`scrollMemory`).
enum HomeBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, readiness, today, week, insights, vo2, links

    /// Sur l'Accueil large, « Aujourd'hui » partage la rangée de la forme du
    /// jour : c'est elle qu'on retrouve en tête.
    func resolved(wide: Bool) -> HomeBlock {
        wide && self == .today ? .readiness : self
    }
}

/// Le contenu de l'Accueil, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : une colonne — en-tête, forme du jour, aujourd'hui, semaine,
/// observations, VO₂max, liens. Large : la disposition du Mac — la phrase du
/// jour en travers, la forme du jour à côté de la colonne « Aujourd'hui »
/// (260 points), puis observations et semaine sur toute la largeur.
struct HomeContent<TrendsDestination: View, CorrelationsDestination: View>: View {
    @ObservedObject var viewModel: CompanionAdvisorViewModel
    @ViewBuilder var trendsDestination: () -> TrendsDestination
    @ViewBuilder var correlationsDestination: () -> CorrelationsDestination

    @Environment(\.isWideLayout) private var isWide

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            CompanionScreenHeader(section: .home, verdict: headline, tint: headlineTint, showsSyncStatus: true)
                .id(HomeBlock.header)

            if viewModel.storeUnavailable {
                EmptyState(title: "Base de données locale indisponible",
                           message: "Redémarrez l'application. Si le problème persiste, vérifiez l'espace disque disponible sur l'iPhone.",
                           systemImage: "exclamationmark.triangle")
            } else if !viewModel.hasLoaded {
                // Premier calcul en cours : les lectures GRDB tournent hors du
                // `MainActor` et peuvent durer si l'import HealthKit tient le
                // verrou. Les rafraîchissements suivants gardent les cartes
                // déjà affichées, il n'y a que ce premier écran à remplir.
                VStack(spacing: HCSpacing.sm) {
                    ProgressView()
                    Text("Calcul en cours…")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 180)
                .hcCard()
            // `isConclusive != true` et non `readiness == nil` : le moteur rend
            // toujours un score, non concluant quand rien n'a été mesuré.
            } else if viewModel.readiness?.isConclusive != true && viewModel.dailyAdvice == nil
                        && viewModel.vo2Trend == nil && viewModel.today == nil {
                EmptyState(title: "Pas encore assez de données",
                           message: "Vos données Santé s'accumulent sur l'iPhone au fil des jours. Revenez bientôt — cet écran n'attend rien du Mac.",
                           systemImage: "clock.arrow.circlepath")
            } else if isWide {
                wideBlocks
            } else {
                narrowBlocks
            }
        }
        .scrollTargetLayout()
    }

    // MARK: - Mises en page

    @ViewBuilder
    private var narrowBlocks: some View {
        readinessSection.id(HomeBlock.readiness)
        todaySection.id(HomeBlock.today)
        weekSection.id(HomeBlock.week)
        insightsSection.id(HomeBlock.insights)
        vo2Section.id(HomeBlock.vo2)
        links.id(HomeBlock.links)
    }

    @ViewBuilder
    private var wideBlocks: some View {
        HStack(alignment: .top, spacing: HCSpacing.lg) {
            readinessSection
                .frame(maxWidth: .infinity, alignment: .topLeading)
            todaySection
                .frame(width: HCLayout.sideColumnWidth)
        }
        .id(HomeBlock.readiness)
        insightsSection.id(HomeBlock.insights)
        weekSection.id(HomeBlock.week)
        vo2Section.id(HomeBlock.vo2)
        links.id(HomeBlock.links)
    }

    // MARK: - En-tête : la phrase du jour

    private var headline: String? {
        if let advice = viewModel.dailyAdvice { return advice.message }
        if let readiness = viewModel.readiness, !readiness.isConclusive {
            return "Le score de forme se construit : il manque encore des mesures pour conclure."
        }
        // Mêmes phrases que l'accueil du Mac (`DashboardView.headlineText`).
        if viewModel.today == nil {
            return "Importez un export Apple Santé ou appairez votre iPhone pour commencer."
        }
        return "Pas assez d'historique pour un conseil du jour : encore quelques jours de mesures."
    }

    private var headlineTint: Color? {
        viewModel.dailyAdvice.map { Self.tint(for: $0.tier) }
    }

    private static func tint(for tier: AdviceTier) -> Color {
        switch tier {
        case .repos: return HCColor.caution
        case .prudence: return HCColor.brand
        case .opportunite: return HCColor.good
        }
    }

    private static func title(for tier: AdviceTier) -> String {
        switch tier {
        case .repos: return "Repos conseillé"
        case .prudence: return "Prudence"
        case .opportunite: return "Opportunité"
        }
    }

    // MARK: - Sections

    @ViewBuilder
    private var readinessSection: some View {
        if let readiness = viewModel.readiness {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Forme du jour") {
                    if let advice = viewModel.dailyAdvice {
                        Tag(text: Self.title(for: advice.tier), color: Self.tint(for: advice.tier))
                    }
                }
                HomeReadinessCard(readiness: readiness)
            }
        }
    }

    @ViewBuilder
    private var todaySection: some View {
        if let today = viewModel.today {
            HomeTodayColumn(today: today, recentDays: viewModel.recentDays)
        }
    }

    @ViewBuilder
    private var weekSection: some View {
        if let thisWeek = viewModel.thisWeek {
            HomeWeekGrid(thisWeek: thisWeek, lastWeek: viewModel.lastWeek)
        }
    }

    @ViewBuilder
    private var insightsSection: some View {
        if !viewModel.insights.isEmpty {
            VStack(alignment: .leading, spacing: HCSpacing.md) {
                SectionHeader("Observations", subtitle: "Ce que les 30 derniers jours disent de vous.")
                InsightList(insights: viewModel.insights)
            }
        }
    }

    @ViewBuilder
    private var vo2Section: some View {
        if let trend = viewModel.vo2Trend {
            HomeVO2Card(trend: trend, alert: viewModel.vo2MaxAlert)
        }
    }

    private var links: some View {
        VStack(spacing: HCSpacing.sm) {
            HomeLinkRow(title: "Voir mes tendances", systemImage: "chart.xyaxis.line",
                        destination: trendsDestination)
            HomeLinkRow(title: "Voir mes corrélations", systemImage: "chart.dots.scatter",
                        destination: correlationsDestination)
        }
    }
}
