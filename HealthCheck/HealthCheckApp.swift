import Sparkle
import SwiftUI

@main
struct HealthCheckApp: App {
    private let store: HealthStore
    private let storeError: Error?
    @StateObject private var importViewModel: ImportViewModel
    @StateObject private var dashboardViewModel: DashboardViewModel
    @StateObject private var trendsViewModel: TrendsViewModel
    @StateObject private var sleepViewModel: SleepViewModel
    @StateObject private var activityViewModel: ActivityViewModel
    @StateObject private var bodyViewModel: BodyViewModel
    @StateObject private var withingsViewModel: WithingsViewModel
    @StateObject private var workoutsViewModel: WorkoutsViewModel
    @StateObject private var correlationsViewModel: CorrelationsViewModel
    @StateObject private var companionViewModel: CompanionViewModel
    @StateObject private var trainingViewModel: TrainingViewModel
    @StateObject private var navigation = NavigationModel()

    // Démarre le cycle Sparkle dès le lancement : la recherche périodique en
    // arrière-plan et l'entrée de menu partagent le même updater.
    //
    // Absent des builds Debug : un build de développement n'a rien à faire
    // branché sur le flux de mises à jour public. Il proposerait de remplacer
    // la copie de travail par la dernière version publiée, et interrogerait
    // GitHub à chaque lancement pendant le développement.
    #if !DEBUG
    private let updaterController = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil
    )
    #endif

    /// Sparkle pour la fenêtre Réglages ; `nil` en Debug, qui n'en a pas.
    private var settingsUpdater: SPUUpdater? {
        #if DEBUG
        nil
        #else
        updaterController.updater
        #endif
    }

    init() {
        // Base illisible, disque plein, droits refusés : on ne crashe pas au
        // lancement. Le store de repli n'a pas de base sous-jacente et n'est
        // jamais interrogé — `body` affiche l'écran d'erreur à la place de
        // `ContentView`, ce qui garde aussi l'import hors de portée : un
        // export de 844 Mo ne doit pas atterrir dans un store jetable.
        var store: HealthStore
        var failure: Error?
        do {
            guard let appSupportRoot = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            else { throw StoreStartupError.noApplicationSupportDirectory }

            let directory = appSupportRoot.appendingPathComponent("HealthCheck", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            store = try HealthStore(path: directory.appendingPathComponent("health.sqlite").path)
        } catch {
            store = HealthStore(unavailable: ())
            failure = error
        }
        self.store = store
        self.storeError = failure
        let resolver = SourcePriorityResolver(priority: ["Watch", "iPhone"])
        _importViewModel = StateObject(wrappedValue: ImportViewModel(importer: HealthExportImporter(store: store)))
        _dashboardViewModel = StateObject(wrappedValue: DashboardViewModel(store: store, resolver: resolver))
        _trendsViewModel = StateObject(wrappedValue: TrendsViewModel(store: store, resolver: resolver))
        _sleepViewModel = StateObject(wrappedValue: SleepViewModel(store: store, resolver: resolver))
        _activityViewModel = StateObject(wrappedValue: ActivityViewModel(store: store, resolver: resolver))
        _bodyViewModel = StateObject(wrappedValue: BodyViewModel(store: store, resolver: resolver))
        _withingsViewModel = StateObject(wrappedValue: WithingsViewModel(store: store))
        _workoutsViewModel = StateObject(wrappedValue: WorkoutsViewModel(store: store))
        _correlationsViewModel = StateObject(wrappedValue: CorrelationsViewModel(store: store, resolver: resolver))
        _companionViewModel = StateObject(wrappedValue: CompanionViewModel(store: store))
        _trainingViewModel = StateObject(wrappedValue: TrainingViewModel(store: store))
        #if DEBUG
        if failure == nil { SnapshotRunner.runIfRequested(store: store, resolver: resolver) }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            if let storeError {
                StoreErrorView(error: storeError)
            } else {
                ContentView(
                    navigation: navigation,
                    importViewModel: importViewModel,
                    dashboardViewModel: dashboardViewModel,
                    trendsViewModel: trendsViewModel,
                    sleepViewModel: sleepViewModel,
                    activityViewModel: activityViewModel,
                    bodyViewModel: bodyViewModel,
                    withingsViewModel: withingsViewModel,
                    workoutsViewModel: workoutsViewModel,
                    correlationsViewModel: correlationsViewModel,
                    companionViewModel: companionViewModel,
                    trainingViewModel: trainingViewModel
                )
            }
        }
        .environment(\.locale, Locale(identifier: "fr_FR"))
        .commands {
            // ⌘1 … ⌘9 : une section par chiffre, dans l'ordre de la barre
            // latérale.
            CommandMenu("Aller à") {
                ForEach(Array(SidebarSelection.allCases.enumerated()), id: \.element) { index, section in
                    Button(section.title) { navigation.selection = section }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
            #if !DEBUG
            CommandGroup(after: .appInfo) {
                CheckForUpdatesView(updater: updaterController.updater)
            }
            #endif
        }

        // ⌘, : les réglages qui existent déjà (sources connectées, mises à
        // jour), regroupés dans la fenêtre standard d'une app Mac.
        Settings {
            if storeError == nil {
                SettingsView(withingsViewModel: withingsViewModel,
                             companionViewModel: companionViewModel,
                             updater: settingsUpdater)
            } else {
                Text("Réglages indisponibles : la base locale n'a pas pu être ouverte.")
                    .foregroundStyle(HCColor.secondaryText)
                    .padding(HCSpacing.xl)
            }
        }
        .environment(\.locale, Locale(identifier: "fr_FR"))
    }
}

enum StoreStartupError: LocalizedError {
    case noApplicationSupportDirectory

    var errorDescription: String? {
        switch self {
        case .noApplicationSupportDirectory:
            return "Dossier Application Support introuvable."
        }
    }
}
