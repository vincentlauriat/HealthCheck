import SwiftUI
import Charts

/// Les blocs de l'Activité auxquels le défilement peut revenir après une
/// rotation ou un pli (`scrollMemory`).
enum ActivityBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, today, history

    /// Sur l'Activité large, les quatorze jours partagent la rangée de
    /// l'effort du jour : c'est elle qu'on retrouve en tête.
    func resolved(wide: Bool) -> ActivityBlock {
        wide && self == .history ? .today : self
    }
}

/// Onglet « Activité » : effort du jour par zone de fréquence cardiaque et
/// historique sur 14 jours, calculés localement par `ActivityViewModel`
/// (partagé avec le Mac). Le contenu est dans `ActivityContent` ; cet écran
/// porte le défilement, sa mémoire et les rafraîchissements.
struct CompanionActivityView: View {
    @ObservedObject var viewModel: ActivityViewModel

    var body: some View {
        ScrollView {
            ActivityContent(viewModel: viewModel)
                .hcScreen()
        }
        .scrollMemory(ActivityBlock.self, key: CompanionSceneStorage.scroll(.activity),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
        .refreshable { try? viewModel.load() }
    }
}

/// Le contenu de l'Activité, sans la `ScrollView` ni les rafraîchissements.
///
/// Étroit : une colonne — en-tête, effort du jour, quatorze jours. Large :
/// l'effort du jour et les quatorze jours côte à côte.
struct ActivityContent: View {
    @ObservedObject var viewModel: ActivityViewModel

    @Environment(\.isWideLayout) private var isWide

    private var isEmpty: Bool { viewModel.today == nil && viewModel.history.isEmpty }
    private var score: Double { viewModel.today?.score ?? 0 }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            // Rien de mesuré : pas de verdict au-dessus d'un écran vide, le
            // nom de la section en tient lieu.
            CompanionScreenHeader(section: .activity,
                                  verdict: isEmpty ? nil : "\(StrainEngine.label(for: score)).",
                                  tint: isEmpty ? nil : Self.severityColor(score))
                .id(ActivityBlock.header)

            if isEmpty {
                EmptyState(title: "Pas encore d'effort mesuré",
                           message: "Portez votre montre pendant l'effort : les zones se calculent à partir de la fréquence cardiaque.",
                           systemImage: "figure.walk")
            } else if isWide {
                HStack(alignment: .top, spacing: HCSpacing.lg) {
                    todaySection
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                    historySection
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
                .id(ActivityBlock.today)
            } else {
                todaySection.id(ActivityBlock.today)
                historySection.id(ActivityBlock.history)
            }
        }
        .scrollTargetLayout()
    }

    /// L'en-tête « Effort du jour » vit dans la carte, comme celui des
    /// quatorze jours dans la sienne : en large, les deux cartes partent de
    /// la même hauteur.
    private var todaySection: some View {
        ActivityHeroCard(strain: viewModel.today,
                         activeEnergy: viewModel.todayActiveEnergy,
                         exerciseMinutes: viewModel.todayExerciseMinutes,
                         maxHeartRateNote: viewModel.maxHeartRate.map { "Zones basées sur votre FC max observée : \(Int($0)) bpm" })
    }

    @ViewBuilder
    private var historySection: some View {
        if !viewModel.history.isEmpty {
            ChartCard("14 derniers jours", subtitle: "Score d'effort quotidien, coloré par intensité.", height: 180) {
                Chart(viewModel.history, id: \.day) { day in
                    BarMark(x: .value("Jour", day.day, unit: .day), y: .value("Effort", day.score))
                        .foregroundStyle(Self.severityColor(day.score))
                        .cornerRadius(3)
                }
                .chartYScale(domain: 0...100)
                .chartReadout(points: viewModel.history.map { HoverPoint(date: $0.day, value: $0.score) },
                              tint: HCColor.brand, accessibilityTitle: "Effort des derniers jours") { "Score \(Int($0.rounded()))" }
            }
        }
    }

    /// Comme sur le Mac (`ActivityView.severityColor`) : pour l'effort, les
    /// couleurs d'état lisent l'intensité, pas la qualité, sur les seuils
    /// historiques 70 / 40.
    static func severityColor(_ score: Double) -> Color {
        switch score {
        case 70...: return HCColor.alert
        case 40..<70: return HCColor.caution
        default: return HCColor.good
        }
    }
}

/// La carte héros de l'effort sur iPhone : son en-tête, l'anneau, son libellé, les
/// calories et minutes d'exercice, puis les minutes par zone sur toute la
/// largeur. Pas la rangée du Mac (zones à côté de l'anneau) : même à 951
/// points, la colonne d'une moitié d'écran n'y suffit pas.
private struct ActivityHeroCard: View {
    let strain: DayStrain?
    let activeEnergy: Double?
    let exerciseMinutes: Double?
    let maxHeartRateNote: String?

    private var score: Double { strain?.score ?? 0 }
    private var tint: Color { ActivityContent.severityColor(score) }
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            SectionHeader("Effort du jour", subtitle: maxHeartRateNote)
            // Aux tailles d'accessibilité, le verdict passe sous l'anneau.
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: HCSpacing.md))
                : AnyLayout(HStackLayout(alignment: .center, spacing: HCSpacing.lg))
            layout {
                // La teinte de l'intensité, comme la carte : l'anneau par
                // défaut jugerait un effort faible comme une mauvaise note.
                ScoreRing(score: score, label: "Effort du jour", size: .medium, tint: tint)
                VStack(alignment: .leading, spacing: HCSpacing.sm) {
                    label
                    if let activeEnergy, let exerciseMinutes {
                        StatText("\(Int(activeEnergy.rounded())) kcal actives", systemImage: MetricStyle.activeEnergy.systemImage)
                        StatText("\(Int(exerciseMinutes.rounded())) min d'exercice", systemImage: MetricStyle.exercise.systemImage)
                    }
                }
            }
            ZoneBars(minutes: strain?.zoneMinutes ?? [0, 0, 0, 0, 0])
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcHeroCard(tint: tint, padding: HCSpacing.lg)
    }

    private var label: some View {
        Text(StrainEngine.label(for: score))
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint)
    }
}
