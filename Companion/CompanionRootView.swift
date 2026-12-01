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

    /// La section gardée en `SceneStorage`, l'accueil si la valeur est
    /// inconnue (version antérieure, valeur abîmée).
    static func restored(from rawValue: String) -> CompanionSection {
        CompanionSection(rawValue: rawValue) ?? .home
    }

    /// Ce que la navigation sélectionne pour cette section : son onglet sous
    /// des onglets, elle-même dans la barre latérale.
    func selection(in shell: CompanionShell) -> CompanionSection {
        shell == .tabs ? tab : self
    }
}

/// Clés de `SceneStorage` : ce qui doit survivre à un changement de
/// navigation (pli, dépli, rotation) et à la relance de l'app.
enum CompanionSceneStorage {
    /// `CompanionSection.rawValue`.
    static let section = "companion.section"
    /// Date de début de la séance choisie, en `timeIntervalSinceReferenceDate`.
    static let selectedWorkout = "companion.workout"

    /// Bloc en tête de l'écran de cette section (`scrollMemory`), une clé
    /// par écran : deux écrans n'ont pas les mêmes blocs.
    static func scroll(_ section: CompanionSection) -> String {
        "companion.scroll.\(section.rawValue)"
    }
}

/// Racine de l'app : des onglets sur un écran étroit (iPhone en portrait,
/// écran extérieur d'un pliable), une barre latérale sur un écran large
/// (iPhone en paysage, écran intérieur déplié, iPad). Le choix se fait sur la
/// largeur mesurée de la fenêtre, jamais sur le modèle d'appareil ni sur la
/// classe de taille. La section ouverte est gardée dans la scène : plier,
/// déplier ou tourner le téléphone change la navigation, pas l'endroit où
/// l'on se trouve.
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

    @SceneStorage(CompanionSceneStorage.section) private var sectionRawValue = CompanionSection.home.rawValue
    @State private var showingSettings = false
    /// Largeur de la fenêtre, marges de sécurité comprises ; `nil` tant
    /// qu'elle n'a pas été mesurée, pour ne pas construire une navigation
    /// qu'on jetterait aussitôt.
    @State private var windowWidth: CGFloat?
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly

    private var section: CompanionSection {
        .restored(from: sectionRawValue)
    }

    private var shell: CompanionShell? {
        windowWidth.map { CompanionLayout.shell(width: $0) }
    }

    private var syncStatus: CompanionSyncStatus {
        viewModel.isPaired ? .paired(lastSync: viewModel.lastSyncDate) : .unpaired
    }

    var body: some View {
        Group {
            switch shell {
            case .tabs:
                tabLayout
            case .sidebar:
                sidebarLayout
            case nil:
                HCColor.screenBackground.ignoresSafeArea()
            }
        }
        .background {
            // La fenêtre entière, pas la zone sûre : en paysage, les marges
            // latérales retireraient sinon plusieurs dizaines de points.
            Color.clear
                .ignoresSafeArea()
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { width in
                    // Visibilité et largeur dans la même transaction : à
                    // 900 points et plus, la barre est ouverte dès le premier
                    // rendu au lieu d'apparaître en glissant.
                    let old = windowWidth.map { CompanionLayout.shell(width: $0) }
                    let new = CompanionLayout.shell(width: width)
                    if new != old, case .sidebar(let visibleByDefault) = new {
                        columnVisibility = visibleByDefault ? .all : .detailOnly
                    }
                    windowWidth = width
                }
        }
        .environment(\.companionSyncStatus, syncStatus)
#if DEBUG
        // Captures au simulateur : `simctl` ne sait pas toucher un onglet.
        // `SIMCTL_CHILD_HC_FIXTURE_SECTION=sleep` ouvre directement la
        // section voulue. Rien de cela en Release.
        .onAppear {
            if let raw = ProcessInfo.processInfo.environment["HC_FIXTURE_SECTION"] {
                sectionRawValue = raw
            }
        }
#endif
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
        // se retrouve en élargissant.
        TabView(selection: Binding(get: { section.selection(in: .tabs) },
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
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: Binding<CompanionSection?>(get: { section },
                                                       set: { select($0) })) {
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
            .safeAreaInset(edge: .bottom) { SyncStatusFooter() }
            .navigationTitle("HealthCheck")
            .toolbar { settingsButton }
        } detail: {
            NavigationStack {
                screen(for: section)
            }
        }
        // Le choix est déjà fait sur la largeur mesurée : en classe compacte
        // (iPhone en paysage), la vue scindée se replierait sinon en pile et
        // ignorerait `columnVisibility`.
        .environment(\.horizontalSizeClass, .regular)
    }

    /// Repliée par défaut, la barre latérale se referme sur le choix fait :
    /// elle s'ouvre pour naviguer, le détail garde ensuite toute la largeur.
    private func select(_ newSection: CompanionSection?) {
        guard let newSection else { return }
        sectionRawValue = newSection.rawValue
        if shell == .sidebar(visibleByDefault: false) {
            columnVisibility = .detailOnly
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
        Group {
            switch section {
            case .home:
                CompanionAdvisorView(viewModel: advisorViewModel, lastSyncDate: viewModel.lastSyncDate,
                                     trendsViewModel: trendsViewModel,
                                     correlationsViewModel: correlationsViewModel)
                    // Sur écran large, les réglages sont dans la barre latérale.
                    .toolbar { if shell == .tabs { settingsButton } }
            case .activity:
                CompanionActivityView(viewModel: activityViewModel)
            case .sleep:
                CompanionSleepView(viewModel: sleepViewModel)
            case .training:
                CompanionTrainingView(viewModel: trainingViewModel, planViewModel: viewModel,
                                      workoutsViewModel: workoutsViewModel)
            case .workouts:
                CompanionWorkoutsView(viewModel: workoutsViewModel)
            case .trends:
                CompanionTrendsView(viewModel: trendsViewModel)
            case .correlations:
                CompanionCorrelationsView(viewModel: correlationsViewModel)
            case .body:
                CompanionBodyView(viewModel: bodyViewModel)
            }
        }
        // Toujours un titre, en ligne : `CompanionScreenHeader` porte la
        // phrase de l'écran, la barre garde le nom pour s'orienter et revenir.
        .navigationTitle(section.title)
        .navigationBarTitleDisplayMode(.inline)
        .background(HCColor.screenBackground)
    }
}

/// Pied de la barre latérale : la fraîcheur de l'envoi au Mac, comme le pied
/// de barre de l'app Mac montre celle de l'iPhone.
private struct SyncStatusFooter: View {
    @Environment(\.companionSyncStatus) private var status

    var body: some View {
        TimelineView(.everyMinute) { context in
            StatusPill(text: status.text(relativeTo: context.date),
                       state: status.state(relativeTo: context.date),
                       systemImage: status == .unpaired ? "circle.dashed" : nil)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, HCSpacing.lg)
        .padding(.vertical, HCSpacing.sm)
    }
}
