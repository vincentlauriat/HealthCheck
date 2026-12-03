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

    /// `healthcheck://section/<section>` : ce qu'ouvre un widget.
    static func deepLink(_ section: CompanionSection) -> URL {
        URL(string: "healthcheck://section/\(section.rawValue)")!
    }

    /// La section d'un lien de widget ; nul pour tout autre lien.
    init?(deepLink url: URL) {
        guard url.scheme == "healthcheck", url.host() == "section",
              let section = CompanionSection(rawValue: url.lastPathComponent) else { return nil }
        self = section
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

/// Ce que les onglets empilent sur un écran étroit : sous Entraînement,
/// Séances puis la séance choisie ; sous l'Accueil, Tendances ou
/// Corrélations.
enum CompanionRoute: Hashable {
    case workouts
    /// Début de la séance, en `timeIntervalSinceReferenceDate`.
    case workout(Double)
    case trends
    case correlations
}

/// La pile de l'onglet Entraînement se déduit de ce que la scène garde (la
/// section, la séance choisie), et inversement. Replier le téléphone sur une
/// séance ouverte en grand la retrouve donc poussée sous Entraînement ›
/// Séances, et non à la racine de l'onglet.
enum CompanionNavigation {
    /// `workout` est la séance choisie quand elle existe dans la liste
    /// chargée : une séance introuvable n'est pas poussée.
    static func trainingPath(section: CompanionSection, workout: Double?) -> [CompanionRoute] {
        guard section == .workouts else { return [] }
        return [.workouts] + (workout.map { [.workout($0)] } ?? [])
    }

    /// La pile de l'onglet Accueil : Tendances ou Corrélations quand la scène
    /// les garde. Replier le téléphone sur Tendances la retrouve poussée sous
    /// l'Accueil, et revenir à l'onglet la rouvre.
    static func homePath(section: CompanionSection) -> [CompanionRoute] {
        switch section {
        case .trends: return [.trends]
        case .correlations: return [.correlations]
        default: return []
        }
    }

    /// La section après un retour arrière (ou une poussée) dans la pile de
    /// l'Accueil : la racine de l'onglet quand la pile est vide. Une écriture
    /// de la pile pendant qu'un autre onglet est ouvert (la pile vide d'un
    /// onglet construit en arrière-plan) ne change pas la section.
    static func homeSection(after path: [CompanionRoute], current: CompanionSection) -> CompanionSection {
        guard current.tab == .home else { return current }
        switch path.last {
        case .trends: return .trends
        case .correlations: return .correlations
        default: return .home
        }
    }

    /// La section qu'ouvre le choix d'un onglet. Revenir à un onglet
    /// retrouve la section qu'on y avait laissée (Entraînement › Séances) ;
    /// toucher l'onglet déjà ouvert revient à sa racine, comme partout sur
    /// iOS.
    static func section(afterSelecting tab: CompanionSection, current: CompanionSection,
                        remembered: [CompanionSection: CompanionSection]) -> CompanionSection {
        guard tab != current.tab else { return tab }
        if let kept = remembered[tab], kept.tab == tab { return kept }
        return tab
    }

    /// La mémoire des onglets après l'affichage de `section` : la dernière
    /// section vue dans chaque onglet.
    static func remembering(_ section: CompanionSection,
                            in remembered: [CompanionSection: CompanionSection]) -> [CompanionSection: CompanionSection] {
        var updated = remembered
        updated[section.tab] = section
        return updated
    }

    /// L'état de scène après « Voir mes séances » : la liste, toujours. Une
    /// séance choisie plus tôt n'est pas rouverte — elle ne revient qu'avec
    /// l'onglet, une rotation ou un pli.
    static func openingWorkoutsList() -> (section: CompanionSection, workout: Double?) {
        (.workouts, nil)
    }

    /// L'état de scène après un retour arrière (ou une poussée) dans la pile.
    /// Comme pour l'Accueil (`homeSection(after:current:)`), une écriture de
    /// la pile pendant qu'un autre onglet est ouvert (la pile vide d'un
    /// onglet construit en arrière-plan) ne change ni la section ni la
    /// séance choisie.
    static func state(after path: [CompanionRoute], current: CompanionSection,
                      workout: Double?) -> (section: CompanionSection, workout: Double?) {
        guard current.tab == .training else { return (current, workout) }
        guard path.first == .workouts else { return (.training, nil) }
        if path.count > 1, case .workout(let time) = path[1] {
            return (.workouts, time)
        }
        return (.workouts, nil)
    }
}

/// Racine de l'app : des onglets sur un écran étroit (iPhone en portrait,
/// écran extérieur d'un pliable), une barre latérale sur un écran large
/// (iPhone en paysage, écran intérieur déplié). Le choix se fait sur la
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
    /// Séance choisie dans Séances : gardée ici, à la racine, parce que la
    /// pile de l'onglet Entraînement en dépend autant que l'écran large.
    @SceneStorage(CompanionSceneStorage.selectedWorkout) private var selectedWorkoutTime: Double?
    @State private var showingSettings = false
    /// Largeur de la fenêtre, marges de sécurité comprises ; `nil` tant
    /// qu'elle n'a pas été mesurée, pour ne pas construire une navigation
    /// qu'on jetterait aussitôt.
    @State private var windowWidth: CGFloat?
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    /// La dernière section vue dans chaque onglet, pour la retrouver en
    /// revenant à l'onglet (`CompanionNavigation.section(afterSelecting:)`).
    @State private var rememberedSections: [CompanionSection: CompanionSection] = [:]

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
            // latérales (62 points de chaque côté sur un iPhone 18) font
            // sinon passer le Pro Max de 956 à 832 points, sous le seuil de
            // la barre ouverte. Le proxy mesure la zone sûre même après
            // `ignoresSafeArea()` : on y rajoute donc les marges.
            Color.clear
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing
                } action: { width in
                    // Visibilité et largeur dans la même transaction : à
                    // 900 points et plus, la barre est ouverte dès le premier
                    // rendu au lieu d'apparaître en glissant.
                    let old = windowWidth.map { CompanionLayout.shell(width: $0) }
                    let new = CompanionLayout.shell(width: width)
                    if new != old, case .sidebar(let visibleByDefault) = new {
                        columnVisibility = visibleByDefault ? .all : .detailOnly
                    }
#if DEBUG
                    if windowWidth == nil { applyFixtureLaunchOptions() }
#endif
                    windowWidth = width
                }
        }
        .environment(\.companionSyncStatus, syncStatus)
#if DEBUG
        .overlay(alignment: .topLeading) { ChartReadoutProbeView() }
#endif
        // Un widget touché : sa section, réglages fermés. Les piles des
        // onglets se déduisent de la section, rien d'autre à remettre.
        .onOpenURL { url in
            guard let target = CompanionSection(deepLink: url) else { return }
            showingSettings = false
            sectionRawValue = target.rawValue
        }
        .onChange(of: sectionRawValue, initial: true) { _, _ in
            rememberedSections = CompanionNavigation.remembering(section, in: rememberedSections)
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

#if DEBUG
    /// Captures au simulateur : `simctl` ne sait ni toucher un onglet ni
    /// choisir une séance. `SIMCTL_CHILD_HC_FIXTURE_SECTION=sleep` ouvre la
    /// section voulue, `SIMCTL_CHILD_HC_FIXTURE_WORKOUT=route` choisit la
    /// séance la plus récente qui a une trace GPS, `=none` n'en choisit
    /// aucune (tests d'interface : la scène gardée par un test précédent ne
    /// décide pas de l'écran de départ). Appliqué avant le premier
    /// rendu de la navigation, comme une scène restaurée après un pli. Rien
    /// de cela en Release.
    private func applyFixtureLaunchOptions() {
        let environment = ProcessInfo.processInfo.environment
        if let raw = environment["HC_FIXTURE_SECTION"] {
            sectionRawValue = raw
        }
        if environment["HC_FIXTURE_WORKOUT"] == "none" {
            selectedWorkoutTime = nil
        }
        if environment["HC_FIXTURE_WORKOUT"] == "route" {
            if !workoutsViewModel.hasLoaded { try? workoutsViewModel.load() }
            selectedWorkoutTime = workoutsViewModel.recentWorkouts
                .first { $0.routeURL != nil }?.startDate.timeIntervalSinceReferenceDate
        }
    }
#endif

    // MARK: - Écran étroit : onglets

    private var tabLayout: some View {
        // Choisir un onglet ouvre la section qu'on y avait laissée ; tant
        // qu'on n'en choisit pas, une section de la barre latérale
        // (Séances…) reste retenue et se retrouve en élargissant.
        TabView(selection: Binding(get: { section.selection(in: .tabs) },
                                   set: { tab in
                                       sectionRawValue = CompanionNavigation.section(
                                           afterSelecting: tab, current: section,
                                           remembered: rememberedSections).rawValue
                                   })) {
            ForEach(CompanionSection.tabs) { tab in
                NavigationStack(path: path(for: tab)) {
                    screen(for: tab)
                        .navigationDestination(for: CompanionRoute.self) { route in
                            switch route {
                            case .workouts:
                                screen(for: .workouts)
                            case .workout:
                                pushedWorkout
                            case .trends:
                                screen(for: .trends)
                            case .correlations:
                                screen(for: .correlations)
                            }
                        }
                }
                .tabItem { Label(tab.title, systemImage: tab.systemImage) }
                .tag(tab)
            }
        }
    }

    private func path(for tab: CompanionSection) -> Binding<[CompanionRoute]> {
        switch tab {
        case .training: return trainingPath
        case .home: return homePath
        default: return .constant([])
        }
    }

    /// La pile de l'onglet Accueil, lue et écrite dans la scène.
    private var homePath: Binding<[CompanionRoute]> {
        Binding(
            get: { CompanionNavigation.homePath(section: section) },
            set: { sectionRawValue = CompanionNavigation.homeSection(after: $0, current: section).rawValue }
        )
    }

    /// La pile de l'onglet Entraînement, lue et écrite dans la scène. La
    /// séance n'est poussée qu'une fois retrouvée dans la liste chargée.
    private var trainingPath: Binding<[CompanionRoute]> {
        Binding(
            get: {
                let workout = workoutsViewModel.workout(startingAt: selectedWorkoutTime)
                return CompanionNavigation.trainingPath(
                    section: section, workout: workout?.startDate.timeIntervalSinceReferenceDate)
            },
            set: { path in
                let state = CompanionNavigation.state(after: path, current: section,
                                                      workout: selectedWorkoutTime)
                sectionRawValue = state.section.rawValue
                selectedWorkoutTime = state.workout
            }
        )
    }

    @ViewBuilder
    private var pushedWorkout: some View {
        if let workout = workoutsViewModel.workout(startingAt: selectedWorkoutTime) {
            WorkoutDetailView(workout: workout)
                .navigationTitle(workout.label)
                .navigationBarTitleDisplayMode(.inline)
                .background(HCColor.screenBackground)
        }
    }

    // MARK: - Écran large : barre latérale

    private var sidebarLayout: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            // Le pied sous la liste, pas en encart par-dessus : dans une
            // fenêtre paysage de 402 points, la liste déborde et ses lignes
            // passaient sous la pastille.
            VStack(spacing: 0) {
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
                .accessibilityIdentifier("sidebar.list")
                SyncStatusFooter()
            }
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
                // Tendances et Corrélations sont des sections : y aller les
                // retient dans la scène, poussées sous l'Accueil, choisies
                // dans la barre latérale.
                CompanionAdvisorView(viewModel: advisorViewModel, lastSyncDate: viewModel.lastSyncDate) { target in
                    sectionRawValue = target.rawValue
                }
                    // Sur écran large, les réglages sont dans la barre latérale.
                    .toolbar { if shell == .tabs { settingsButton } }
            case .activity:
                CompanionActivityView(viewModel: activityViewModel)
            case .sleep:
                CompanionSleepView(viewModel: sleepViewModel)
            case .training:
                // Séances est une section : y aller la retient dans la scène,
                // poussée sous des onglets, choisie dans la barre latérale.
                // Le lien ouvre toujours la liste : une séance choisie plus
                // tôt ne revient qu'avec l'onglet, une rotation ou un pli.
                CompanionTrainingView(viewModel: trainingViewModel, planViewModel: viewModel) {
                    let state = CompanionNavigation.openingWorkoutsList()
                    sectionRawValue = state.section.rawValue
                    selectedWorkoutTime = state.workout
                }
            case .workouts:
                // Sous des onglets, la pile de la racine pousse la séance ;
                // dans la barre latérale, un détail étroit la pousse lui-même.
                CompanionWorkoutsView(viewModel: workoutsViewModel, selection: $selectedWorkoutTime,
                                      pushesSelection: shell != .tabs)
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
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("sidebar.syncFooter")
    }
}
