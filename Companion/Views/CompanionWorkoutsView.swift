import SwiftUI
import Charts

/// Sous-écran « Séances » de l'onglet Entraînement : le volume des douze
/// dernières semaines, puis les sorties récentes avec leurs chiffres et leurs
/// traces GPS — le tout lu localement, sans le Mac.
///
/// Sur un écran large (pliable déplié), deux volets : la liste à gauche, la
/// séance choisie à droite avec sa trace en grand.
struct CompanionWorkoutsView: View {
    @ObservedObject var viewModel: WorkoutsViewModel
    @State private var expandedWorkout: Date?
    /// Séance affichée dans le volet de détail ; la plus récente par défaut.
    /// Gardée dans la scène par sa date de début (secondes depuis la date de
    /// référence de `Date`), pour survivre à un pli, un dépli ou une rotation.
    @SceneStorage(CompanionSceneStorage.selectedWorkout) private var selectedWorkoutTime: Double?

    private var selectedWorkout: Date? {
        get { selectedWorkoutTime.map(Date.init(timeIntervalSinceReferenceDate:)) }
        nonmutating set { selectedWorkoutTime = newValue?.timeIntervalSinceReferenceDate }
    }

    var body: some View {
        content
            .measuringWideLayout()
            .background(Color(.systemGroupedBackground))
            .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }

    /// `WideOrNarrow` lit la largeur mesurée par `measuringWideLayout()` :
    /// une vue ne voit pas l'environnement que ses propres modificateurs
    /// posent, seuls ses enfants le voient.
    private var content: some View {
        WideOrNarrow(wide: { twoPane }, narrow: { singleColumn })
    }

    // MARK: - Écran large : deux volets

    private var selected: WorkoutItem? {
        viewModel.recentWorkouts.first { $0.startDate == selectedWorkout } ?? viewModel.recentWorkouts.first
    }

    private var twoPane: some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    weekCard
                    ForEach(viewModel.recentWorkouts, id: \.startDate) { workout in
                        Button {
                            selectedWorkout = workout.startDate
                        } label: {
                            workoutRow(workout, isSelected: workout.startDate == selected?.startDate)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            // Assez pour lire une ligne, et le reste (au moins 320 points dès
            // 600 de large) pour la séance et sa carte.
            .frame(width: 280)
            .refreshable { try? viewModel.load() }

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let workout = selected {
                        workoutDetail(workout)
                    } else {
                        emptyState
                    }
                    if viewModel.weeklyVolumes.contains(where: { $0.totalMinutes > 0 }) {
                        volumeChart
                    }
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func workoutRow(_ workout: WorkoutItem, isSelected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(workout.label).font(.callout.weight(.semibold))
                Spacer()
                if workout.routeURL != nil {
                    Image(systemName: "map").font(.caption).foregroundStyle(.secondary)
                }
            }
            Text(workout.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                .font(.caption)
                .foregroundStyle(.secondary)
            statsLine(workout)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(isSelected ? Color.accentColor.opacity(0.15) : Color(.secondarySystemGroupedBackground),
                    in: RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func workoutDetail(_ workout: WorkoutItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(workout.label).font(.title2.bold())
            Text(workout.startDate.formatted(.dateTime.weekday(.wide).day().month(.wide).hour().minute()))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            // Grille souple : les chiffres passent à la ligne au lieu de
            // déborder quand le volet de détail est étroit.
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), alignment: .leading)],
                      alignment: .leading, spacing: 12) {
                if let minutes = workout.minutes {
                    detailFigure("Durée", value: "\(Int(minutes.rounded())) min")
                }
                if let km = workout.distanceKm {
                    detailFigure("Distance", value: "\(km.formatted(.number.precision(.fractionLength(1)))) km")
                }
                if let minutes = workout.minutes, let km = workout.distanceKm, km > 0 {
                    detailFigure("Allure", value: PaceEngine.paceText(minutesPerKm: minutes / km) + " /km")
                }
                if let hr = workout.averageHeartRate {
                    detailFigure("FC moyenne", value: "\(Int(hr.rounded())) bpm")
                }
                if let kcal = workout.energyKcal {
                    detailFigure("Énergie", value: "\(Int(kcal.rounded())) kcal")
                }
            }
            if let routeURL = workout.routeURL {
                CompanionRouteMapView(routeURL: routeURL, height: 380)
            } else {
                Label("Pas de trace GPS pour cette séance.", systemImage: "map")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
    }

    private func detailFigure(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.semibold)).monospacedDigit()
        }
        .accessibilityElement(children: .combine)
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "Aucune séance",
            systemImage: "figure.run",
            description: Text("Vos sorties enregistrées par la montre apparaîtront ici.")
        )
        .padding(.top, 40)
    }

    // MARK: - Écran étroit : une colonne

    private var singleColumn: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 18) {
                if viewModel.recentWorkouts.isEmpty {
                    emptyState
                } else {
                    weekCard
                    if viewModel.weeklyVolumes.contains(where: { $0.totalMinutes > 0 }) {
                        volumeChart
                    }
                    ForEach(viewModel.recentWorkouts, id: \.startDate) { workout in
                        workoutCard(workout)
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity)
        }
        .refreshable { try? viewModel.load() }
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Cette semaine", systemImage: "calendar")
                .font(.headline)
            Text("\(viewModel.thisWeekCount) séance\(viewModel.thisWeekCount > 1 ? "s" : "") · \(Int(viewModel.thisWeekMinutes.rounded())) min · \(Int(viewModel.thisWeekKcal.rounded())) kcal")
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }

    private var volumeChart: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Volume hebdomadaire — 12 semaines")
                .font(.headline)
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
            .frame(height: 200)
            .chartLegend(position: .bottom, spacing: 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
    }

    private func workoutCard(_ workout: WorkoutItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(workout.label).font(.headline)
            Text(workout.startDate.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).hour().minute()))
                .font(.caption)
                .foregroundStyle(.secondary)

            statsLine(workout)

            if let routeURL = workout.routeURL {
                Button {
                    expandedWorkout = expandedWorkout == workout.startDate ? nil : workout.startDate
                } label: {
                    Label(expandedWorkout == workout.startDate ? "Masquer la trace" : "Trace GPS",
                          systemImage: "map")
                        .font(.caption)
                }
                .buttonStyle(.borderless)

                if expandedWorkout == workout.startDate {
                    CompanionRouteMapView(routeURL: routeURL)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.background, in: RoundedRectangle(cornerRadius: 8))
    }

    /// Chaque valeur n'apparaît que si elle existe : une séance sans
    /// distance ni FC n'affiche pas de zéro fabriqué.
    private func statsLine(_ workout: WorkoutItem) -> some View {
        HStack(spacing: 12) {
            if let minutes = workout.minutes {
                Text("\(Int(minutes.rounded())) min")
            }
            if let km = workout.distanceKm {
                Text("\(km.formatted(.number.precision(.fractionLength(1)))) km")
            }
            if let kcal = workout.energyKcal {
                Text("\(Int(kcal.rounded())) kcal")
            }
            if let hr = workout.averageHeartRate {
                Text("\(Int(hr.rounded())) bpm")
            }
        }
        .font(.caption)
        .monospacedDigit()
        .foregroundStyle(.secondary)
    }
}
