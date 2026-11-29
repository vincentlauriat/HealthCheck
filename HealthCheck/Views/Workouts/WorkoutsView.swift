import SwiftUI

/// L'écran Séances : une liste maître à gauche, groupée par semaine, et à
/// droite soit la séance sélectionnée, soit la vue d'ensemble de la semaine.
/// C'est la seule section qui n'est pas un simple défilement vertical — une
/// séance se compare aux autres, il faut les garder sous les yeux.
struct WorkoutsView: View {
    @ObservedObject var viewModel: WorkoutsViewModel
    /// La séance sélectionnée, identifiée par son début : `WorkoutItem` n'a
    /// pas d'identifiant propre et deux séances ne commencent pas à la même
    /// seconde.
    @State private var selection: Date?

    /// Teinte des séances dans toute l'app : celle de l'exercice.
    static let tint = MetricStyle.exercise.tint

    var body: some View {
        Group {
            if viewModel.recentWorkouts.isEmpty {
                // Une colonne de liste vide ne guiderait vers rien : la vue
                // d'ensemble prend toute la largeur et porte l'état vide.
                WorkoutsOverview(viewModel: viewModel)
            } else {
                HStack(spacing: 0) {
                    WorkoutList(sections: sections, selection: $selection)
                        .frame(width: HCLayout.sideColumnWidth)
                    Divider()
                    detail
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
    }

    /// Après un import, la séance sélectionnée peut avoir disparu de la
    /// liste des 25 dernières : on retombe alors sur la vue d'ensemble
    /// plutôt que d'afficher un détail orphelin.
    @ViewBuilder
    private var detail: some View {
        if let selection, let workout = viewModel.recentWorkouts.first(where: { $0.startDate == selection }) {
            WorkoutDetail(workout: workout)
        } else {
            WorkoutsOverview(viewModel: viewModel)
        }
    }

    // MARK: - Regroupement par semaine

    private var sections: [WorkoutWeekSection] {
        let calendar = Calendar.current
        let now = Date.now
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        let lastWeek = thisWeek.flatMap { calendar.date(byAdding: .weekOfYear, value: -1, to: $0) }

        // Les séances arrivent déjà triées de la plus récente à la plus
        // ancienne ; on conserve cet ordre en groupant sans retrier.
        var ordered: [Date] = []
        var byWeek: [Date: [WorkoutItem]] = [:]
        for workout in viewModel.recentWorkouts {
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: workout.startDate)?.start ?? workout.startDate
            if byWeek[weekStart] == nil { ordered.append(weekStart) }
            byWeek[weekStart, default: []].append(workout)
        }

        return ordered.map { weekStart in
            let title: String
            if weekStart == thisWeek {
                title = "Cette semaine"
            } else if weekStart == lastWeek {
                title = "Semaine dernière"
            } else {
                title = "Semaine du \(HCFormat.shortDate(weekStart))"
            }
            return WorkoutWeekSection(weekStart: weekStart, title: title, workouts: byWeek[weekStart] ?? [])
        }
    }
}

/// Une semaine de la liste maître.
struct WorkoutWeekSection: Identifiable {
    let weekStart: Date
    let title: String
    let workouts: [WorkoutItem]

    var id: Date { weekStart }
}

// MARK: - Formats partagés par la liste et le détail

enum WorkoutFormat {
    /// « 12,4 km »
    static func distance(_ km: Double) -> String {
        km.formatted(.number.precision(.fractionLength(1))) + " km"
    }

    /// « 1 h 02 », « 45 min »
    static func duration(_ minutes: Double) -> String {
        PaceEngine.durationText(minutes: minutes)
    }

    /// « 18:30 »
    static func hour(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(HCFormat.locale))
    }
}
