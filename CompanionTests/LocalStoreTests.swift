import XCTest
@testable import HealthCheckCompanion

final class LocalStoreTests: XCTestCase {
    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("localstore-\(UUID().uuidString)", isDirectory: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func test_init_createsDirectoryAndUsableStore() throws {
        let local = try LocalStore(applicationSupportDirectory: tempDir)
        let start = Date(timeIntervalSince1970: 1_755_900_000)
        let batch = ExchangeBatch(
            records: [ExchangeRecord(type: "HKQuantityTypeIdentifierStepCount", sourceName: "Watch",
                device: nil, unit: "count", value: 42, startDate: start,
                endDate: start.addingTimeInterval(300), creationDate: nil)],
            sleep: [], workouts: [])

        XCTAssertEqual(try local.importer.ingest(batch), 1)
        let stored = try local.healthStore.records(
            type: "HKQuantityTypeIdentifierStepCount",
            from: start.addingTimeInterval(-1), to: start.addingTimeInterval(3600))
        XCTAssertEqual(stored.count, 1)
        XCTAssertEqual(stored.first?.value, 42)
    }

    func test_init_persistsDatabaseFileInGivenDirectory() throws {
        _ = try LocalStore(applicationSupportDirectory: tempDir)
        let dbPath = tempDir.appendingPathComponent("health.sqlite").path
        XCTAssertTrue(FileManager.default.fileExists(atPath: dbPath))
    }

    /// Renversement assumé du 2026-09-01 : `NoOpImporter` rendait 0 sans lever,
    /// ce qui, depuis que l'ingestion locale a ses propres ancres, ferait
    /// avancer l'ancre sur des données écrites nulle part — perdues pour
    /// toujours. Lever est ce qui garantit la relecture à la passe suivante.
    func test_noOpImporter_throws_soTheLocalAnchorNeverAdvancesOnDataItDroppped() {
        let importer = NoOpImporter()
        XCTAssertThrowsError(try importer.ingest(ExchangeBatch(records: [], sleep: [], workouts: [])))
    }

    func test_init_usesADistinctDirectoryForLocalAnchors() throws {
        let store = try LocalStore(applicationSupportDirectory: tempDir)
        XCTAssertEqual(store.anchors.directory.lastPathComponent, AnchorStore.localSubdirectory)
        XCTAssertNotEqual(store.anchors.directory.lastPathComponent, AnchorStore.macSubdirectory,
                          "partager le répertoire des ancres du Mac annulerait toute la séparation")
    }

    // MARK: - Données de capture (DEBUG)

#if DEBUG
    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }

    private func read(_ url: URL) throws -> String {
        String(decoding: try Data(contentsOf: url), as: UTF8.self)
    }

    /// La base et ses journaux sont remplacés, les traces aussi, et le
    /// marqueur est posé.
    func test_seedFixture_replacesDatabaseAndRoutes_thenWritesMarker() throws {
        let base = tempDir.appendingPathComponent("base", isDirectory: true)
        let fixture = tempDir.appendingPathComponent("fixture", isDirectory: true)
        try write("ancienne", to: base.appendingPathComponent("health.sqlite"))
        try write("journal", to: base.appendingPathComponent("health.sqlite-wal"))
        try write("ancienne trace", to: base.appendingPathComponent("routes/old.gpx"))
        try write("capture", to: fixture.appendingPathComponent("health.sqlite"))
        try write("nouvelle trace", to: fixture.appendingPathComponent("routes/new.gpx"))

        try LocalStore.seedFixtureIfRequested(into: base, environment: [
            "HC_FIXTURE_DB": fixture.appendingPathComponent("health.sqlite").path,
            "HC_FIXTURE_ROUTES": fixture.appendingPathComponent("routes").path
        ])

        let fm = FileManager.default
        XCTAssertEqual(try read(base.appendingPathComponent("health.sqlite")), "capture")
        XCTAssertFalse(fm.fileExists(atPath: base.appendingPathComponent("health.sqlite-wal").path))
        XCTAssertFalse(fm.fileExists(atPath: base.appendingPathComponent("routes/old.gpx").path))
        XCTAssertEqual(try read(base.appendingPathComponent("routes/new.gpx")), "nouvelle trace")
        XCTAssertTrue(fm.fileExists(atPath: base.appendingPathComponent("HC_FIXTURE_DONE").path))
    }

    /// Une fois le marqueur posé, les lancements suivants gardent la base.
    func test_seedFixture_skipsWhenMarkerPresent() throws {
        let base = tempDir.appendingPathComponent("base", isDirectory: true)
        let fixture = tempDir.appendingPathComponent("fixture.sqlite")
        try write("locale", to: base.appendingPathComponent("health.sqlite"))
        try write("", to: base.appendingPathComponent("HC_FIXTURE_DONE"))
        try write("capture", to: fixture)

        try LocalStore.seedFixtureIfRequested(into: base, environment: ["HC_FIXTURE_DB": fixture.path])

        XCTAssertEqual(try read(base.appendingPathComponent("health.sqlite")), "locale")
    }

    /// Une source introuvable ne supprime rien.
    func test_seedFixture_missingSource_keepsDatabase() throws {
        let base = tempDir.appendingPathComponent("base", isDirectory: true)
        try write("locale", to: base.appendingPathComponent("health.sqlite"))

        XCTAssertThrowsError(try LocalStore.seedFixtureIfRequested(
            into: base, environment: ["HC_FIXTURE_DB": tempDir.appendingPathComponent("absente.sqlite").path]))

        XCTAssertEqual(try read(base.appendingPathComponent("health.sqlite")), "locale")
        XCTAssertFalse(FileManager.default.fileExists(atPath: base.appendingPathComponent("HC_FIXTURE_DONE").path))
    }

    /// Des traces introuvables ne suppriment rien non plus : ni la base, ni
    /// les traces locales.
    func test_seedFixture_missingRoutesSource_keepsDatabaseAndRoutes() throws {
        let base = tempDir.appendingPathComponent("base", isDirectory: true)
        let fixture = tempDir.appendingPathComponent("fixture.sqlite")
        try write("locale", to: base.appendingPathComponent("health.sqlite"))
        try write("trace locale", to: base.appendingPathComponent("routes/old.gpx"))
        try write("capture", to: fixture)

        XCTAssertThrowsError(try LocalStore.seedFixtureIfRequested(into: base, environment: [
            "HC_FIXTURE_DB": fixture.path,
            "HC_FIXTURE_ROUTES": tempDir.appendingPathComponent("absentes").path
        ]))

        XCTAssertEqual(try read(base.appendingPathComponent("health.sqlite")), "locale")
        XCTAssertEqual(try read(base.appendingPathComponent("routes/old.gpx")), "trace locale")
        XCTAssertFalse(FileManager.default.fileExists(atPath: base.appendingPathComponent("HC_FIXTURE_DONE").path))
    }
#endif
}
