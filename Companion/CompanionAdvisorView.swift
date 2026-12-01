import SwiftUI

/// Accueil : la phrase du jour, la forme, les chiffres du jour avec leurs sept
/// derniers jours, la semaine, les observations et la VO₂max — calculés
/// localement (`CompanionAdvisorViewModel`), jamais depuis le Mac. Le contenu
/// est dans `HomeContent` ; cet écran porte le défilement, sa mémoire et les
/// rafraîchissements.
struct CompanionAdvisorView: View {
    @ObservedObject var viewModel: CompanionAdvisorViewModel
    let lastSyncDate: Date?
    @ObservedObject var trendsViewModel: TrendsViewModel
    @ObservedObject var correlationsViewModel: CorrelationsViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            HomeContent(viewModel: viewModel) {
                CompanionTrendsView(viewModel: trendsViewModel)
                    .navigationTitle("Tendances")
                    .navigationBarTitleDisplayMode(.inline)
            } correlationsDestination: {
                CompanionCorrelationsView(viewModel: correlationsViewModel)
                    .navigationTitle("Corrélations")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .hcScreen()
        }
        .scrollMemory(HomeBlock.self, key: CompanionSceneStorage.scroll(.home),
                      isReady: viewModel.hasLoaded)
        .task { if !viewModel.hasLoaded { await viewModel.refresh() } }
        .onChange(of: lastSyncDate) { _, _ in Task { await viewModel.refresh() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await viewModel.refresh() } }
        }
        .refreshable { await viewModel.refresh() }
    }
}
