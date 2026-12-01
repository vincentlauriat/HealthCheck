import Foundation

/// Store HealthKit local à l'iPhone, alimenté directement par les lectures
/// HealthKit déjà effectuées par HealthKitReaderLive — indépendant du Mac.
/// Spec: docs/superpowers/specs/2026-08-28-shared-analysis-foundation-design.md §5.
struct LocalStore {
    let healthStore: HealthStore
    let routeStore: RouteStore
    let importer: CompanionImporter
    /// Ancres propres à l'ingestion locale (`anchors-local`), jamais celles du
    /// push vers le Mac : vierges au premier passage, elles font relire la
    /// fenêtre initiale de 180 jours et rattrapent l'historique que les
    /// synchros antérieures à ce store avaient déjà consommé.
    let anchors: AnchorStore

    init(applicationSupportDirectory: URL? = nil) throws {
        let base = applicationSupportDirectory
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
#if DEBUG
        try Self.seedFixtureIfRequested(into: base)
#endif
        healthStore = try HealthStore(path: base.appendingPathComponent("health.sqlite").path)
        routeStore = RouteStore(directory: base.appendingPathComponent("routes", isDirectory: true))
        importer = CompanionImporter(store: healthStore, routeStore: routeStore)
        anchors = AnchorStore(directory: base.appendingPathComponent(AnchorStore.localSubdirectory, isDirectory: true))
    }
}

#if DEBUG
extension LocalStore {
    /// Captures d'écran au simulateur : `HC_FIXTURE_DB` (et facultativement
    /// `HC_FIXTURE_ROUTES`) désignent une base et des traces à installer à la
    /// place des données locales, une seule fois — le marqueur
    /// `HC_FIXTURE_DONE` empêche de les réécraser à chaque lancement. Rien de
    /// ceci n'existe dans une version Release.
    ///
    /// `xcrun simctl launch --terminate-running-process <appareil> <bundle>`
    /// avec `SIMCTL_CHILD_HC_FIXTURE_DB=<chemin>` dans l'environnement.
    static func seedFixtureIfRequested(into base: URL,
                                       environment: [String: String] = ProcessInfo.processInfo.environment) throws {
        guard let database = environment["HC_FIXTURE_DB"] else { return }
        let fileManager = FileManager.default
        let marker = base.appendingPathComponent("HC_FIXTURE_DONE")
        guard !fileManager.fileExists(atPath: marker.path) else { return }

        let source = URL(fileURLWithPath: database)
        // Une variable mal orthographiée ne doit pas coûter la base locale :
        // on ne supprime rien tant que les sources ne sont pas lisibles —
        // les traces comprises, vérifiées avant d'avoir touché à la base.
        guard fileManager.isReadableFile(atPath: source.path) else {
            throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: database])
        }
        let routesSource = environment["HC_FIXTURE_ROUTES"]
        if let routesSource {
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: routesSource, isDirectory: &isDirectory), isDirectory.boolValue,
                  fileManager.isReadableFile(atPath: routesSource) else {
                throw CocoaError(.fileReadNoSuchFile, userInfo: [NSFilePathErrorKey: routesSource])
            }
        }
        let store = base.appendingPathComponent("health.sqlite")
        // Le journal WAL et la mémoire partagée de l'ancienne base ne doivent
        // pas survivre à côté de la nouvelle : SQLite les rejouerait dessus.
        for suffix in ["", "-wal", "-shm"] {
            let url = URL(fileURLWithPath: store.path + suffix)
            if fileManager.fileExists(atPath: url.path) { try fileManager.removeItem(at: url) }
        }
        try fileManager.copyItem(at: source, to: store)

        if let routes = routesSource {
            let destination = base.appendingPathComponent("routes", isDirectory: true)
            if fileManager.fileExists(atPath: destination.path) { try fileManager.removeItem(at: destination) }
            try fileManager.copyItem(at: URL(fileURLWithPath: routes, isDirectory: true), to: destination)
        }
        try Data().write(to: marker)
    }
}
#endif

/// Repli quand LocalStore ne peut pas s'ouvrir (ex: disque plein) : le push
/// vers le Mac continue, seule l'autonomie locale est perdue pour cette
/// session — spec §8, "ne doit pas régresser la synchro Mac existante".
struct NoOpImporter: LocalIngesting {
    /// Lève plutôt que de rendre 0 : c'est ce qui empêche `SyncEngine`
    /// d'avancer l'ancre locale sur des données qui n'ont été écrites nulle
    /// part. Elles seront relues à la prochaine passe, quand le store sera
    /// peut-être de nouveau ouvrable.
    func ingest(_ batch: ExchangeBatch) throws -> Int { throw HealthStoreError.unavailable }
}
