import SwiftUI

struct ContentView: View {
    @ObservedObject var navigation: NavigationModel
    @ObservedObject var importViewModel: ImportViewModel
    @ObservedObject var dashboardViewModel: DashboardViewModel
    @ObservedObject var trendsViewModel: TrendsViewModel
    @ObservedObject var sleepViewModel: SleepViewModel
    @ObservedObject var activityViewModel: ActivityViewModel
    @ObservedObject var bodyViewModel: BodyViewModel
    @ObservedObject var withingsViewModel: WithingsViewModel
    @ObservedObject var workoutsViewModel: WorkoutsViewModel
    @ObservedObject var correlationsViewModel: CorrelationsViewModel
    @ObservedObject var companionViewModel: CompanionViewModel
    @ObservedObject var trainingViewModel: TrainingViewModel

    var body: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detail
                .toolbar { toolbarContent }
        }
        .frame(minWidth: HCLayout.windowMinWidth, minHeight: HCLayout.windowMinHeight)
        .task { withingsViewModel.autoSyncIfNeeded() }
        .task { companionViewModel.startServer() }
        .onChange(of: importViewModel.lastSummary?.recordsInserted) { _, _ in reloadAfterImport() }
        .onChange(of: withingsViewModel.syncGeneration) { _, _ in reloadAfterWithings() }
        .onChange(of: companionViewModel.syncGeneration) { _, _ in reloadAfterCompanion() }
    }

    // MARK: - Barre latérale

    private var sidebar: some View {
        List(selection: $navigation.selection) {
            ForEach(SidebarSelection.Group.allCases, id: \.self) { group in
                Section(group.rawValue) {
                    ForEach(SidebarSelection.sections(in: group)) { section in
                        sidebarRow(section)
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        .safeAreaInset(edge: .bottom) {
            sidebarFooter
        }
    }

    private func sidebarRow(_ section: SidebarSelection) -> some View {
        Label {
            Text(section.title)
        } icon: {
            Image(systemName: section.systemImage)
                .foregroundStyle(section.tint)
        }
        .badge(section == .data && companionViewModel.pairingCode != nil ? "code" : nil)
        .tag(section)
    }

    /// Le rappel permanent de la fraîcheur des données, visible depuis
    /// n'importe quelle section.
    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 6) {
            Divider()
            HStack(spacing: 8) {
                Circle().fill(syncStatus.state.color).frame(width: 7, height: 7)
                VStack(alignment: .leading, spacing: 1) {
                    Text(syncStatus.title).font(.caption.weight(.medium))
                    Text(syncStatus.detail).font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
            .padding(.top, 4)
        }
        .background(.bar)
    }

    // MARK: - Détail

    @ViewBuilder
    private var detail: some View {
        switch navigation.selection ?? .home {
        case .home:
            DashboardView(viewModel: dashboardViewModel)
                .navigationTitle("Accueil")
        case .sleep:
            SleepView(viewModel: sleepViewModel)
                .navigationTitle("Sommeil")
        case .activity:
            ActivityView(viewModel: activityViewModel)
                .navigationTitle("Effort")
        case .workouts:
            WorkoutsView(viewModel: workoutsViewModel)
                .navigationTitle("Séances")
        case .body:
            BodyView(viewModel: bodyViewModel)
                .navigationTitle("Corps")
        case .training:
            TrainingView(viewModel: trainingViewModel)
                .navigationTitle("Plan d'entraînement")
        case .correlations:
            CorrelationsView(viewModel: correlationsViewModel)
                .navigationTitle("Corrélations")
        case .trends:
            TrendsView(viewModel: trendsViewModel)
                .navigationTitle("Tendances")
        case .data:
            SourcesView(importViewModel: importViewModel,
                        withingsViewModel: withingsViewModel,
                        companionViewModel: companionViewModel)
                .navigationTitle("Données")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                reloadAll()
            } label: {
                Label("Recalculer", systemImage: "arrow.clockwise")
            }
            .help("Recalculer toutes les sections à partir de la base locale")
            .keyboardShortcut("r", modifiers: .command)
        }
    }

    // MARK: - Fraîcheur des données

    private struct SyncStatus {
        let title: String
        let detail: String
        let state: HCState
    }

    private var syncStatus: SyncStatus {
        let sources: [(String, Date)] = [
            ("iPhone", companionViewModel.lastSyncDate),
            ("Withings", withingsViewModel.lastSyncDate)
        ].compactMap { name, date in date.map { (name, $0) } }

        guard let freshest = sources.max(by: { $0.1 < $1.1 }) else {
            return SyncStatus(title: "Aucune synchronisation", detail: "Importez un export ou appairez l'iPhone",
                              state: .neutral)
        }
        let age = Date.now.timeIntervalSince(freshest.1)
        let state: HCState = age < 36 * 3600 ? .good : (age < 4 * 86_400 ? .caution : .alert)
        return SyncStatus(title: "Synchronisé \(HCFormat.relative(freshest.1))",
                          detail: "\(freshest.0) · \(HCFormat.shortDate(freshest.1))",
                          state: state)
    }

    // MARK: - Rechargements

    private func reloadAll() {
        try? dashboardViewModel.load()
        try? trainingViewModel.load(readiness: dashboardViewModel.readiness)
        try? sleepViewModel.load()
        try? activityViewModel.load()
        try? bodyViewModel.load(period: .oneYear)
        try? workoutsViewModel.load()
        try? correlationsViewModel.load()
        try? trendsViewModel.load(period: .sixMonths)
    }

    private func reloadAfterImport() {
        try? dashboardViewModel.load()
        try? trainingViewModel.load(readiness: dashboardViewModel.readiness)
        try? sleepViewModel.load()
        try? activityViewModel.load()
        try? bodyViewModel.load(period: .oneYear)
        try? workoutsViewModel.load()
        try? correlationsViewModel.load()
    }

    private func reloadAfterWithings() {
        try? dashboardViewModel.load()
        try? bodyViewModel.load(period: .oneYear)
        try? trendsViewModel.load(period: .sixMonths)
    }

    private func reloadAfterCompanion() {
        try? dashboardViewModel.load()
        try? trainingViewModel.load(readiness: dashboardViewModel.readiness)
        try? sleepViewModel.load()
        try? activityViewModel.load()
        try? workoutsViewModel.load()
        try? correlationsViewModel.load()
        try? trendsViewModel.load(period: .sixMonths)
    }
}
