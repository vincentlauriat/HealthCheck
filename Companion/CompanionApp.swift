import SwiftUI
import HealthKit
import os.log

@main
struct CompanionApp: App {
    private let healthStore: HKHealthStore
    private let reader: HealthKitReaderLive
    private let engine: SyncEngine
    private let client: MacClient
    private let backgroundSyncCoalescer = SyncCoalescer()
    @StateObject private var viewModel: CompanionViewModel
    @StateObject private var advisorViewModel: CompanionAdvisorViewModel
    @StateObject private var activityViewModel: ActivityViewModel
    @StateObject private var sleepViewModel: SleepViewModel
    @StateObject private var trainingViewModel: TrainingViewModel
    @StateObject private var workoutsViewModel: WorkoutsViewModel
    @StateObject private var trendsViewModel: TrendsViewModel
    @StateObject private var correlationsViewModel: CorrelationsViewModel
    @StateObject private var bodyViewModel: BodyViewModel
    @AppStorage(CompanionOnboarding.completedKey) private var onboardingCompleted = false
    /// L'écran d'accueil, présenté par `launch()` quand il a lieu d'être.
    @State private var showsOnboarding = false

    init() {
        let store = HKHealthStore() // UNE seule instance pour le reader et le background delivery
        healthStore = store
        let reader = HealthKitReaderLive(store: store)
        let tokenStore = KeychainTokenStore()
        let client = MacClient(endpointProvider: BonjourEndpointProvider(), tokenStore: tokenStore)
        let anchors = AnchorStore()
        let advisorStore: HealthStore
        let localImporter: LocalIngesting
        let localAnchors: AnchorStore
        // Le `RouteStore` du conteneur, jamais celui par défaut : c'est là que
        // `CompanionImporter` écrit les GPX des séances lues dans HealthKit.
        let localRouteStore: RouteStore
        do {
            let localStore = try LocalStore()
            advisorStore = localStore.healthStore
            localImporter = localStore.importer
            localAnchors = localStore.anchors
            localRouteStore = localStore.routeStore
        } catch {
            os_log(.error, "LocalStore indisponible, mode relais seul: %{public}@", String(describing: error))
            advisorStore = HealthStore(unavailable: ())
            localImporter = NoOpImporter()
            // Jamais le répertoire par défaut : ce serait celui du push vers le
            // Mac. `NoOpImporter` lève, donc rien n'y sera jamais écrit.
            localAnchors = AnchorStore(subdirectory: AnchorStore.localSubdirectory)
            // Sans `LocalStore`, il n'y a de toute façon aucune séance à lire.
            localRouteStore = RouteStore()
        }
        let engine = SyncEngine(reader: reader, pusher: client, anchors: anchors,
                                localAnchors: localAnchors, localImporter: localImporter)
        self.reader = reader
        self.client = client
        self.engine = engine
        let viewModel = CompanionViewModel(
            engine: engine, pairer: client, tokenStore: tokenStore, anchors: anchors, planFetcher: client)
        _viewModel = StateObject(wrappedValue: viewModel)
        // Le bouton « Synchroniser » du widget : même envoi que l'écran
        // Réglages. Posé ici et non dans `start()` : l'action peut réveiller
        // l'app en arrière-plan, sans scène ni écran.
        SyncIntentBridge.handler = { await viewModel.syncNow() }
        _advisorViewModel = StateObject(wrappedValue: CompanionAdvisorViewModel(
            store: advisorStore, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"])))
        _activityViewModel = StateObject(wrappedValue: ActivityViewModel(
            store: advisorStore, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"])))
        _sleepViewModel = StateObject(wrappedValue: SleepViewModel(
            store: advisorStore, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"])))
        // Pas de résolveur de source ici : la charge se calcule sur la table
        // `workout`, où la déduplication a déjà eu lieu à l'insertion.
        _trainingViewModel = StateObject(wrappedValue: TrainingViewModel(store: advisorStore))
        _workoutsViewModel = StateObject(wrappedValue: WorkoutsViewModel(
            store: advisorStore, routeStore: localRouteStore))
        _trendsViewModel = StateObject(wrappedValue: TrendsViewModel(
            store: advisorStore, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"])))
        _correlationsViewModel = StateObject(wrappedValue: CorrelationsViewModel(
            store: advisorStore, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"])))
        _bodyViewModel = StateObject(wrappedValue: BodyViewModel(
            store: advisorStore, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"])))
    }

    var body: some Scene {
        WindowGroup {
            CompanionRootView(viewModel: viewModel, advisorViewModel: advisorViewModel,
                              activityViewModel: activityViewModel,
                              sleepViewModel: sleepViewModel,
                              trainingViewModel: trainingViewModel,
                              workoutsViewModel: workoutsViewModel,
                              trendsViewModel: trendsViewModel,
                              correlationsViewModel: correlationsViewModel,
                              bodyViewModel: bodyViewModel)
                .environment(\.locale, Locale(identifier: "fr_FR"))
                .task { await launch() }
                .fullScreenCover(isPresented: $showsOnboarding) {
                    CompanionOnboardingView {
                        onboardingCompleted = true
                        showsOnboarding = false
                        Task { await start() }
                    }
                    .interactiveDismissDisabled()
                    .environment(\.locale, Locale(identifier: "fr_FR"))
                }
        }
    }

    /// Premier lancement : l'écran d'accueil d'abord, la demande d'accès à
    /// Santé ensuite (`start()`, sur « Continuer »). Les lancements suivants
    /// démarrent directement.
    private func launch() async {
        guard reader.isAvailable else { return }
        var fixture = CompanionOnboarding.Fixture.none
#if DEBUG
        fixture = CompanionOnboarding.Fixture(environment: ProcessInfo.processInfo.environment)
#endif
        // Ni la base de capture ni un écran déjà passé n'ont besoin de
        // demander à HealthKit où en est l'autorisation.
        let status: HKAuthorizationRequestStatus = fixture == .none && !onboardingCompleted
            ? await reader.authorizationRequestStatus()
            : .unnecessary
        if CompanionOnboarding.shouldMarkCompleted(completed: onboardingCompleted, requestStatus: status,
                                                   fixture: fixture) {
            onboardingCompleted = true
        }
        let isForeground = UIApplication.shared.applicationState != .background
        if CompanionOnboarding.shouldShow(completed: onboardingCompleted, requestStatus: status,
                                          fixture: fixture, isForeground: isForeground) {
            showsOnboarding = true
        } else {
            await start()
        }
    }

    /// Autorisation, base locale, synchro en arrière-plan — dans cet ordre :
    /// rien ne se lit ni ne s'enregistre avant la réponse à la demande.
    private func start() async {
#if DEBUG
        // Captures au simulateur (`HC_FIXTURE_DB`, cf. `LocalStore`) :
        // la feuille d'autorisation Santé masquerait l'écran et
        // `simctl` ne sait pas la fermer ; la base de capture n'a
        // de toute façon rien à recevoir de HealthKit.
        guard ProcessInfo.processInfo.environment["HC_FIXTURE_DB"] == nil else {
            await advisorViewModel.refresh()
            return
        }
#endif
        try? await reader.requestAuthorization()
        // Avant toute chose : remplir la base de l'iPhone. Sans
        // ceci, rien n'alimentait l'écran Conseils à l'ouverture —
        // ni le Mac ni l'appairage n'entrent en jeu, donc pas de
        // découverte Bonjour ni de timeout réseau à subir ici.
        await engine.ingestLocalData()
        await advisorViewModel.refresh()
        BackgroundSync.register(store: healthStore) { [engine, backgroundSyncCoalescer] in
            await backgroundSyncCoalescer.run {
                _ = await engine.syncAll()
            }
        }
    }
}
