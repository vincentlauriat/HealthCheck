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
        WorkoutWeekSection.grouping(viewModel.recentWorkouts, now: Date.now, calendar: Calendar.current)
    }
}

