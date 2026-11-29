import SwiftUI

/// L'écran Entraînement : la course visée et son compte à rebours en
/// verdict, puis ce qui le nourrit — allures, saison, vue d'ensemble, la
/// semaine en cours, charge et VO₂max — et enfin l'historique, semaine
/// par semaine. Cette vue ne fait que composer : chaque section vit dans
/// son propre fichier de `Views/Training/`.
struct TrainingView: View {
    @ObservedObject var viewModel: TrainingViewModel

    /// Semaines dépliées (à venir comme passées), par lundi.
    @State private var expandedWeeks: Set<Date> = []
    /// « Pourquoi ? » déplié, par séance (`lundi-index`).
    @State private var expandedRationale: String?
    @State private var showingPlanExplainer = false
    /// La feuille du formulaire : `nil` fermée, sinon la course à modifier
    /// (ou aucune, pour en créer une).
    @State private var goalForm: GoalFormRequest?
    @State private var goalPendingDeletion: RaceGoal?
    @State private var showingDeleteConfirmation = false
    @State private var errorMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: HCSpacing.xl) {
                if let goal = viewModel.goal, let plan = viewModel.plan {
                    GoalHero(goal: goal, plan: plan, showingPlanExplainer: $showingPlanExplainer)
                    if let guide = viewModel.paceGuide {
                        PaceGuideCard(guide: guide)
                    } else if goal.objective == .targetTime {
                        PaceUnavailableNote()
                    }
                    SeasonSection(races: viewModel.upcomingGoals, activeGoal: goal,
                                  onAdd: { goalForm = GoalFormRequest(goal: nil) },
                                  onEdit: { goalForm = GoalFormRequest(goal: $0) },
                                  onRemove: { goalPendingDeletion = $0 })
                    PlanOverviewChart(plan: plan, weekReviews: viewModel.weekReviews)
                    if let progress = viewModel.progress {
                        WeekSessionsSection(progress: progress, monday: TrainingLabels.currentMonday,
                                            hrMax: plan.hrMax, paceGuide: viewModel.paceGuide,
                                            averageHeartRates: viewModel.averageHeartRates,
                                            expandedRationale: $expandedRationale)
                    }
                    LoadAndVO2Section(assessment: viewModel.assessment, vo2Status: viewModel.vo2MaxStatus)
                    UpcomingWeeksSection(plan: plan, paceGuide: viewModel.paceGuide,
                                         expandedWeeks: $expandedWeeks)
                    PastWeeksSection(reviews: viewModel.weekReviews, hrMax: plan.hrMax,
                                     paceGuide: viewModel.paceGuide,
                                     averageHeartRates: viewModel.averageHeartRates,
                                     expandedWeeks: $expandedWeeks, expandedRationale: $expandedRationale)
                    deleteSection
                } else {
                    emptyState
                    LoadAndVO2Section(assessment: viewModel.assessment, vo2Status: viewModel.vo2MaxStatus)
                }
            }
            .hcScreen()
        }
        .task { if !viewModel.hasLoaded { try? viewModel.load() } }
        .sheet(item: $goalForm) { request in
            RaceGoalFormSheet(viewModel: viewModel, editingGoal: request.goal)
        }
        .alert("Erreur", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog("Supprimer cet objectif ?", isPresented: $showingDeleteConfirmation,
                            titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { deleteGoal() }
            Button("Annuler", role: .cancel) {}
        } message: {
            Text("Le plan associé disparaîtra. Cette action est irréversible.")
        }
        .confirmationDialog("Retirer cette course de la saison ?",
                            isPresented: Binding(get: { goalPendingDeletion != nil },
                                                 set: { if !$0 { goalPendingDeletion = nil } }),
                            titleVisibility: .visible) {
            Button("Retirer", role: .destructive) { deletePendingGoal() }
            Button("Annuler", role: .cancel) { goalPendingDeletion = nil }
        } message: {
            Text("Le plan sera recalculé sans elle.")
        }
    }

    // MARK: - État vide

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: HCSpacing.xl) {
            ScreenHeader(eyebrow: "Entraînement",
                         title: "Aucun objectif de course : créez-en un pour obtenir un plan personnalisé.",
                         tint: HCColor.brand)
            EmptyState(title: "Aucun objectif de course",
                       message: "Créez un objectif pour obtenir un plan d'entraînement personnalisé.",
                       systemImage: "target")
            Button("Créer un objectif…") { goalForm = GoalFormRequest(goal: nil) }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
    }

    // MARK: - Suppression

    private var deleteSection: some View {
        Button("Supprimer l'objectif", role: .destructive) {
            showingDeleteConfirmation = true
        }
        .padding(.top, HCSpacing.sm)
    }

    private func deleteGoal() {
        do {
            try viewModel.deleteActiveGoal()
            try viewModel.load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deletePendingGoal() {
        guard let goal = goalPendingDeletion else { return }
        goalPendingDeletion = nil
        do {
            try viewModel.deleteGoal(id: goal.id)
            try viewModel.load()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

/// Ce que la feuille du formulaire doit présenter. Un identifiant neuf à
/// chaque ouverture : `.sheet(item:)` recrée ainsi le formulaire vierge,
/// ou prérempli avec la course, sans état résiduel de l'ouverture précédente.
private struct GoalFormRequest: Identifiable {
    let id = UUID()
    let goal: RaceGoal?
}
