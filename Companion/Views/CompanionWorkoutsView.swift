import SwiftUI
import Charts

/// Les blocs de Séances (écran étroit) auxquels le défilement peut revenir
/// après une rotation ou un pli (`scrollMemory`). L'écran large n'en a pas :
/// c'est la séance choisie qu'on y retrouve.
enum WorkoutsBlock: String, CompanionScrollAnchor, CaseIterable {
    case header, week, volume, list

    func resolved(wide: Bool) -> WorkoutsBlock { self }
}

/// Sous-écran « Séances » de l'onglet Entraînement : la semaine en cours, le
/// volume des douze dernières semaines, puis les sorties récentes groupées
/// par semaine — le tout lu localement, sans le Mac.
///
/// Étroit : une colonne ; toucher une séance la pousse. Large : comme sur le
/// Mac, la liste à gauche (260 points) et à droite la séance choisie, ou la
/// vue d'ensemble quand rien n'est choisi. La sélection est gardée dans la
/// scène par la racine (`companion.workout`) : tourner ou plier le téléphone
/// retrouve la même séance, poussée sur l'écran étroit.
struct CompanionWorkoutsView: View {
    @ObservedObject var viewModel: WorkoutsViewModel
    /// Début de la séance choisie (`timeIntervalSinceReferenceDate`).
    @Binding var selection: Double?
    /// Sous des onglets, la pile de la racine pousse la séance ; dans la
    /// barre latérale, un détail trop étroit pour deux volets la pousse
    /// lui-même.
    var pushesSelection = false

    var body: some View {
        WideOrNarrow(wide: { twoPane }, narrow: { singleColumn })
            .measuringWideLayout()
            .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }

    private var selected: WorkoutItem? {
        viewModel.workout(startingAt: selection)
    }

    private func select(_ workout: WorkoutItem) {
        selection = workout.startDate.timeIntervalSinceReferenceDate
    }

    // MARK: - Écran étroit : une colonne

    private var singleColumn: some View {
        ScrollView {
            WorkoutsOverviewContent(viewModel: viewModel, showsList: true, onSelect: select)
                .hcScreen()
        }
        .scrollMemory(WorkoutsBlock.self, key: CompanionSceneStorage.scroll(.workouts),
                      isReady: viewModel.hasLoaded)
        .refreshable { try? viewModel.load() }
        .navigationDestination(isPresented: Binding(
            get: { pushesSelection && selected != nil },
            set: { if !$0 { selection = nil } }
        )) {
            if let selected {
                WorkoutDetailView(workout: selected)
                    .navigationTitle(selected.label)
                    .navigationBarTitleDisplayMode(.inline)
                    .background(HCColor.screenBackground)
            }
        }
    }

    // MARK: - Écran large : deux volets

    @ViewBuilder
    private var twoPane: some View {
        if viewModel.recentWorkouts.isEmpty {
            // Une colonne de liste vide ne guiderait vers rien : la vue
            // d'ensemble prend toute la largeur et porte l'état vide.
            overviewPane
        } else {
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    WorkoutsList(weeks: weeks, selection: selected?.startDate, onSelect: select,
                                 onOverview: { selection = nil })
                        .padding(.vertical, HCSpacing.md)
                        .padding(.horizontal, HCSpacing.sm)
                }
                .frame(width: HCLayout.sideColumnWidth)
                .refreshable { try? viewModel.load() }

                Divider().ignoresSafeArea(edges: .bottom)

                Group {
                    if let selected {
                        WorkoutDetailView(workout: selected)
                    } else {
                        overviewPane
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var overviewPane: some View {
        ScrollView {
            WorkoutsOverviewContent(viewModel: viewModel, showsList: false, onSelect: select)
                .hcScreen()
        }
        // Le volet est la moitié d'un écran large : une seule colonne.
        .environment(\.isWideLayout, false)
        .refreshable { try? viewModel.load() }
    }

    private var weeks: [WorkoutWeekSection] {
        WorkoutWeekSection.grouping(viewModel.recentWorkouts, now: viewModel.now(), calendar: viewModel.calendar)
    }
}

/// La vue d'ensemble des séances : l'en-tête, la semaine en cours, le
/// volume sur douze semaines et, sur l'écran étroit, la liste.
private struct WorkoutsOverviewContent: View {
    @ObservedObject var viewModel: WorkoutsViewModel
    let showsList: Bool
    let onSelect: (WorkoutItem) -> Void

    private var isEmpty: Bool { viewModel.recentWorkouts.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            CompanionScreenHeader(section: .workouts,
                                  verdict: isEmpty ? nil : headline,
                                  tint: isEmpty ? nil : HCColor.brand)
                .id(WorkoutsBlock.header)

            if isEmpty {
                EmptyState(title: "Aucune séance",
                           message: "Vos sorties enregistrées par la montre apparaîtront ici.",
                           systemImage: "figure.run")
                    .id(WorkoutsBlock.week)
            } else {
                weekCard.id(WorkoutsBlock.week)
            }

            if viewModel.weeklyVolumes.contains(where: { $0.totalMinutes > 0 }) {
                volumeCard.id(WorkoutsBlock.volume)
            }

            if showsList && !isEmpty {
                WorkoutsList(weeks: WorkoutWeekSection.grouping(viewModel.recentWorkouts, now: viewModel.now(),
                                                                  calendar: viewModel.calendar),
                             selection: nil, onSelect: onSelect, onOverview: nil)
                    .id(WorkoutsBlock.list)
            }
        }
        .scrollTargetLayout()
    }

    /// « 3 séances cette semaine : 2 h 14 et 1 240 kcal. » — la phrase du Mac.
    private var headline: String {
        let count = viewModel.thisWeekCount
        guard count > 0 else { return "Aucune séance cette semaine." }
        let sessions = count == 1 ? "1 séance" : "\(count) séances"
        var parts: [String] = []
        if viewModel.thisWeekMinutes > 0 { parts.append(WorkoutFormat.duration(viewModel.thisWeekMinutes)) }
        if viewModel.thisWeekKcal > 0 {
            parts.append(viewModel.thisWeekKcal.formatted(.number.precision(.fractionLength(0))) + " kcal")
        }
        guard !parts.isEmpty else { return "\(sessions) cette semaine." }
        return "\(sessions) cette semaine : \(parts.joined(separator: " et "))."
    }

    /// Les trois tuiles du Mac, en ligne quand elles tiennent, l'une sous
    /// l'autre sinon.
    private var weekCard: some View {
        VStack(alignment: .leading, spacing: HCSpacing.md) {
            SectionHeader("Cette semaine")
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: HCSpacing.lg) { tiles }
                VStack(alignment: .leading, spacing: HCSpacing.md) { tiles }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .hcCard()
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var tiles: some View {
        StatTile(style: MetricStyle(title: "Séances", unit: "", systemImage: "figure.run", tint: MetricStyle.exercise.tint),
                 value: "\(viewModel.thisWeekCount)", layout: .compact)
        StatTile(style: MetricStyle(title: "Durée", unit: "", systemImage: "clock.fill", tint: HCColor.Metric.blue),
                 value: WorkoutFormat.duration(viewModel.thisWeekMinutes), layout: .compact)
        StatTile(style: MetricStyle(title: "Calories", unit: "kcal", systemImage: "flame.fill", tint: HCColor.Metric.red),
                 value: viewModel.thisWeekKcal.formatted(.number.precision(.fractionLength(0))), layout: .compact)
    }

    /// Les barres d'une semaine couvrent toute la semaine : la lecture se
    /// pose en son milieu, et annonce le lundi.
    private static let halfWeek: TimeInterval = 3.5 * 86_400

    private var volumeCard: some View {
        ChartCard("Volume hebdomadaire", subtitle: "Minutes par activité sur les 12 dernières semaines.", height: 200) {
            Chart {
                ForEach(viewModel.weeklyVolumes, id: \.weekStart) { week in
                    ForEach(week.minutesByActivity.sorted(by: { $0.key < $1.key }), id: \.key) { activity, minutes in
                        BarMark(
                            x: .value("Semaine", week.weekStart, unit: .weekOfYear),
                            y: .value("Minutes", minutes)
                        )
                        .foregroundStyle(by: .value("Activité", activity))
                    }
                }
            }
            .chartLegend(position: .bottom, spacing: 8)
            .chartReadout(points: viewModel.weeklyVolumes.map {
                              HoverPoint(date: $0.weekStart.addingTimeInterval(Self.halfWeek), value: $0.totalMinutes)
                          },
                          tint: HCColor.brand,
                          accessibilityTitle: "Volume hebdomadaire",
                          dateFormat: { "Sem. du " + HCFormat.shortDate($0.addingTimeInterval(-Self.halfWeek)) },
                          format: { "\(Int($0.rounded())) min" })
        }
    }
}

/// La liste des séances groupées par semaine. Sur l'écran large, une ligne
/// « Vue d'ensemble » en tête revient au résumé, et la séance choisie est
/// surlignée.
private struct WorkoutsList: View {
    let weeks: [WorkoutWeekSection]
    /// Début de la séance choisie ; `nil` sur l'écran étroit.
    let selection: Date?
    let onSelect: (WorkoutItem) -> Void
    /// Présent seulement sur l'écran large.
    let onOverview: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: HCSpacing.lg) {
            if let onOverview {
                Button(action: onOverview) {
                    HStack(spacing: HCSpacing.md) {
                        IconBadge(systemImage: "square.grid.2x2", tint: HCColor.brand, size: 30)
                        Text("Vue d'ensemble").font(.callout.weight(.semibold))
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, HCSpacing.sm)
                    .padding(.vertical, HCSpacing.sm)
                    .background(selection == nil ? HCColor.brand.opacity(0.15) : Color.clear,
                                in: RoundedRectangle(cornerRadius: HCRadius.inner, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == nil ? .isSelected : [])
            }

            ForEach(weeks) { week in
                VStack(alignment: .leading, spacing: HCSpacing.sm) {
                    Text(week.title).hcEyebrow()
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, HCSpacing.md)
                    VStack(spacing: 0) {
                        ForEach(Array(week.workouts.enumerated()), id: \.element.startDate) { index, workout in
                            Button { onSelect(workout) } label: {
                                CompanionWorkoutRow(workout: workout, isSelected: workout.startDate == selection)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("workout.row")
                            if index < week.workouts.count - 1 {
                                Divider().padding(.leading, 50)
                            }
                        }
                    }
                    .padding(HCSpacing.xs)
                    .hcCard(padding: 0)
                }
            }
        }
    }
}
