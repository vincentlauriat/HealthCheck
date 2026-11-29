import SwiftUI

/// Les sections de l'app. Sur un écran étroit, cinq d'entre elles sont des
/// onglets et les trois autres (Séances, Tendances, Corrélations) des
/// sous-écrans ; sur un écran large, toutes ont leur place dans la barre
/// latérale.
enum CompanionSection: String, CaseIterable, Identifiable {
    case home, activity, sleep, training, workouts, trends, correlations, body

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Accueil"
        case .activity: return "Activité"
        case .sleep: return "Sommeil"
        case .training: return "Entraînement"
        case .workouts: return "Séances"
        case .trends: return "Tendances"
        case .correlations: return "Corrélations"
        case .body: return "Corps"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "heart.text.square"
        case .activity: return "figure.walk"
        case .sleep: return "moon.zzz.fill"
        case .training: return "figure.run"
        case .workouts: return "list.bullet"
        case .trends: return "chart.xyaxis.line"
        case .correlations: return "point.3.connected.trianglepath.dotted"
        case .body: return "figure"
        }
    }

    /// Les onglets de l'écran étroit, dans l'ordre.
    static let tabs: [CompanionSection] = [.home, .activity, .sleep, .training, .body]

    /// L'onglet qui contient la section sur un écran étroit. Replier le
    /// téléphone sur « Séances » ouvre donc l'onglet Entraînement, d'où
    /// « Voir mes séances » y mène.
    var tab: CompanionSection {
        switch self {
        case .workouts: return .training
        case .trends, .correlations: return .home
        default: return self
        }
    }
}

/// Racine de l'app : des onglets sur un écran étroit (iPhone classique, écran
/// extérieur d'un pliable), une barre latérale sur un écran large (écran
/// intérieur déplié, iPad). La section ouverte est gardée dans la scène :
/// plier ou déplier le téléphone change la navigation, pas l'endroit où l'on
/// se trouve.
///
/// L'appairage et l'envoi au Mac restent un écran de réglages : c'est une
/// configuration, pas une destination quotidienne.
struct CompanionRootView: View {
    @ObservedObject var viewModel: CompanionViewModel
    @ObservedObject var advisorViewModel: CompanionAdvisorViewModel
    @ObservedObject var activityViewModel: ActivityViewModel
    @ObservedObject var sleepViewModel: SleepViewModel
    @ObservedObject var trainingViewModel: TrainingViewModel
    @ObservedObject var workoutsViewModel: WorkoutsViewModel
    @ObservedObject var trendsViewModel: TrendsViewModel
    @ObservedObject var correlationsViewModel: CorrelationsViewModel
    @ObservedObject var bodyViewModel: BodyViewModel

    @Environment(\.horizontalSizeClass) private var sizeClass
    @SceneStorage("companion.section") private var sectionRawValue = CompanionSection.home.rawValue
    @State private var showingSettings = false

    private var section: CompanionSection {
        CompanionSection(rawValue: sectionRawValue) ?? .home
    }

    var body: some View {
        Group {
            if sizeClass == .regular {
                sidebarLayout
            } else {
                tabLayout
            }
        }
        .sheet(isPresented: $showingSettings) {
            NavigationStack {
                CompanionSyncView(viewModel: viewModel)
                    .navigationTitle("Réglages")
                    .toolbar {
                        Button("Fermer") { showingSettings = false }
                    }
            }
        }
    }

    // MARK: - Écran étroit : onglets

    private var tabLayout: some View {
        // Choisir un onglet remplace la section ; tant qu'on n'en choisit
        // pas, une section de la barre latérale (Séances…) reste retenue et
        // se retrouve en dépliant.
        TabView(selection: Binding(get: { section.tab },
                                   set: { sectionRawValue = $0.rawValue })) {
            ForEach(CompanionSection.tabs) { tab in
                NavigationStack {
                    screen(for: tab)
                }
                .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                .tag(tab)
            }
        }
    }

    // MARK: - Écran large : barre latérale

    private var sidebarLayout: some View {
        NavigationSplitView {
            List(selection: Binding<CompanionSection?>(get: { section },
                                                       set: { if let s = $0 { sectionRawValue = s.rawValue } })) {
                Section("Aujourd'hui") {
                    sidebarRow(.home)
                    sidebarRow(.activity)
                    sidebarRow(.sleep)
                }
                Section("Entraînement") {
                    sidebarRow(.training)
                    sidebarRow(.workouts)
                }
                Section("Analyse") {
                    sidebarRow(.trends)
                    sidebarRow(.correlations)
                    sidebarRow(.body)
                }
            }
            .navigationTitle("HealthCheck")
            .toolbar { settingsButton }
        } detail: {
            NavigationStack {
                screen(for: section)
            }
        }
    }

    private func sidebarRow(_ section: CompanionSection) -> some View {
        Label(section.title, systemImage: section.systemImage)
            .tag(section)
    }

    // MARK: - Écrans

    private var settingsButton: some View {
        Button {
            showingSettings = true
        } label: {
            Label("Réglages", systemImage: "gearshape")
        }
    }

    @ViewBuilder
    private func screen(for section: CompanionSection) -> some View {
        switch section {
        case .home:
            CompanionAdvisorView(viewModel: advisorViewModel, lastSyncDate: viewModel.lastSyncDate,
                                 trendsViewModel: trendsViewModel,
                                 correlationsViewModel: correlationsViewModel)
                .navigationTitle(section.title)
                // Sur écran large, les réglages sont dans la barre latérale.
                .toolbar { if sizeClass != .regular { settingsButton } }
        case .activity:
            CompanionActivityView(viewModel: activityViewModel).navigationTitle(section.title)
        case .sleep:
            CompanionSleepView(viewModel: sleepViewModel).navigationTitle(section.title)
        case .training:
            CompanionTrainingView(viewModel: trainingViewModel, planViewModel: viewModel,
                                  workoutsViewModel: workoutsViewModel)
                .navigationTitle(section.title)
        case .workouts:
            CompanionWorkoutsView(viewModel: workoutsViewModel).navigationTitle(section.title)
        case .trends:
            CompanionTrendsView(viewModel: trendsViewModel).navigationTitle(section.title)
        case .correlations:
            CompanionCorrelationsView(viewModel: correlationsViewModel).navigationTitle(section.title)
        case .body:
            CompanionBodyView(viewModel: bodyViewModel).navigationTitle(section.title)
        }
    }
}
