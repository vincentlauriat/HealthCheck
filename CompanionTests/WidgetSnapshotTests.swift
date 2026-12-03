import XCTest
@testable import HealthCheckCompanion

/// Le résumé que l'app dépose pour les widgets et Siri : sa lecture, son
/// écriture, et ce qu'on en dit (date, ton, phrases de Siri).
final class WidgetSnapshotTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 8, _ min: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    private func snapshot(generatedAt: Date, readiness: WidgetSnapshot.Readiness? = .init(score: 78, label: "Bonne forme", isConclusive: true),
                          night: WidgetSnapshot.Night? = nil, weight: WidgetSnapshot.Weight? = nil,
                          version: Int = WidgetSnapshot.currentVersion) -> WidgetSnapshot {
        WidgetSnapshot(version: version, generatedAt: generatedAt, readiness: readiness, night: night,
                       weight: weight, lastSync: nil)
    }

    private func temporaryDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    // MARK: - Store

    func test_store_roundTrip() throws {
        let store = WidgetSnapshotStore(directory: try temporaryDirectory())
        let written = snapshot(generatedAt: date(2026, 12, 3),
                               night: .init(night: date(2026, 12, 2, 23), asleepHours: 7.2, deepHours: 1.1,
                                            remHours: 1.6, coreHours: 4.5, score: 82),
                               weight: .init(day: date(2026, 12, 3, 7), kg: 87.8, headline: "87,8 kg, poids stable sur 4 semaines."))
        try store.write(written)
        XCTAssertEqual(store.read(), written)
    }

    func test_store_missingFile_readsAsNil() throws {
        XCTAssertNil(WidgetSnapshotStore(directory: try temporaryDirectory()).read())
    }

    /// Un fichier abîmé se lit comme une absence : jamais de plantage, jamais de zéro.
    func test_store_corruptFile_readsAsNil() throws {
        let directory = try temporaryDirectory()
        try Data("{".utf8).write(to: directory.appendingPathComponent(WidgetSnapshotStore.fileName))
        XCTAssertNil(WidgetSnapshotStore(directory: directory).read())
    }

    /// Un résumé d'une autre version de l'app (plus ancienne ou plus récente) n'est pas lu.
    func test_store_otherVersion_readsAsNil() throws {
        let store = WidgetSnapshotStore(directory: try temporaryDirectory())
        try store.write(snapshot(generatedAt: date(2026, 12, 3), version: 99))
        XCTAssertNil(store.read())
    }

    func test_store_nilDirectory_readsNilAndWriteDoesNotThrow() throws {
        let store = WidgetSnapshotStore(directory: nil)
        XCTAssertNoThrow(try store.write(snapshot(generatedAt: date(2026, 12, 3))))
        XCTAssertNil(store.read())
    }

    // MARK: - Date

    func test_dayLabel_sameDayIsToday() {
        XCTAssertEqual(WidgetText.dayLabel(for: date(2026, 12, 3, 7), now: date(2026, 12, 3, 22), calendar: calendar),
                       "aujourd'hui")
    }

    /// Calculé à 23 h 50, lu à 0 h 05 : c'est le score d'hier.
    func test_dayLabel_rollsOverAtMidnight() {
        XCTAssertEqual(WidgetText.dayLabel(for: date(2026, 12, 2, 23, 50), now: date(2026, 12, 3, 0, 5), calendar: calendar),
                       "hier")
    }

    func test_dayLabel_olderShowsTheDate() {
        XCTAssertEqual(WidgetText.dayLabel(for: date(2026, 11, 30), now: date(2026, 12, 3), calendar: calendar),
                       "lun. 30 nov.")
    }

    // MARK: - Ton

    /// Comme `HomeReadinessCard` : un score trop incomplet n'est pas jugé.
    func test_readinessTone_inconclusiveIsNeutral() {
        XCTAssertEqual(WidgetText.readinessTone(.init(score: 90, label: "Excellente", isConclusive: false)), .neutral)
        XCTAssertEqual(WidgetText.readinessTone(.init(score: 90, label: "Excellente", isConclusive: true)), .good)
    }

    // MARK: - Siri

    func test_placeholderText_whenNoSnapshot() {
        let now = date(2026, 12, 3)
        XCTAssertEqual(WidgetText.siriReadiness(nil, now: now, calendar: calendar), WidgetText.placeholder)
        XCTAssertEqual(WidgetText.siriNight(nil, now: now, calendar: calendar), WidgetText.placeholder)
        XCTAssertEqual(WidgetText.siriWeight(nil, now: now, calendar: calendar), WidgetText.placeholder)
    }

    func test_siriReadiness_todayAndYesterday() {
        let today = WidgetText.siriReadiness(snapshot(generatedAt: date(2026, 12, 3, 7)), now: date(2026, 12, 3, 9),
                                             calendar: calendar)
        XCTAssertTrue(today.contains("78 sur 100"), today)
        XCTAssertTrue(today.contains("78 sur 100, bonne forme"), today)
        XCTAssertFalse(today.lowercased().contains("hier"), today)

        let yesterday = WidgetText.siriReadiness(snapshot(generatedAt: date(2026, 12, 2, 7)), now: date(2026, 12, 3, 9),
                                                 calendar: calendar)
        XCTAssertTrue(yesterday.hasPrefix("Hier"), yesterday)
    }

    func test_siriNight_usesTheAppDurationFormat() {
        let s = snapshot(generatedAt: date(2026, 12, 3),
                         night: .init(night: date(2026, 12, 2, 23), asleepHours: 7.2, deepHours: 1.1,
                                      remHours: 1.6, coreHours: 4.5, score: 82))
        let text = WidgetText.siriNight(s, now: date(2026, 12, 3, 9), calendar: calendar)
        XCTAssertTrue(text.contains(SleepPhaseStyle.formatHours(7.2)), text)
        XCTAssertTrue(text.contains("score 82 sur 100"), text)
    }

    func test_siriWeight_isTheHeadline() {
        let headline = "87,8 kg, poids en baisse : \u{2212}0,30 kg par semaine."
        let s = snapshot(generatedAt: date(2026, 12, 3),
                         weight: .init(day: date(2026, 12, 3, 7), kg: 87.8, headline: headline))
        let text = WidgetText.siriWeight(s, now: date(2026, 12, 3, 9), calendar: calendar)
        XCTAssertTrue(text.contains(headline), text)
    }

    // MARK: - Relecture finale : rien d'ancien sans sa date

    /// La jauge de l'écran verrouillé n'a pas de place pour une date : le
    /// score d'hier n'y figure pas.
    func test_gaugeScore_onlyTodaysConclusiveScore() {
        let s = snapshot(generatedAt: date(2026, 12, 2, 23, 50))
        XCTAssertEqual(WidgetText.gaugeScore(s, now: date(2026, 12, 2, 23, 55), calendar: calendar), 78)
        XCTAssertNil(WidgetText.gaugeScore(s, now: date(2026, 12, 3, 0, 5), calendar: calendar))
        let inconclusive = snapshot(generatedAt: date(2026, 12, 3), readiness: .init(score: 90, label: "Excellente forme", isConclusive: false))
        XCTAssertNil(WidgetText.gaugeScore(inconclusive, now: date(2026, 12, 3, 9), calendar: calendar))
    }

    /// Une pesée ancienne porte son jour sur le widget.
    func test_weightLine_olderWeighingCarriesItsDay() {
        let headline = "87,8 kg, poids stable sur 4 semaines."
        let today = WidgetSnapshot.Weight(day: date(2026, 12, 3, 7), kg: 87.8, headline: headline)
        XCTAssertEqual(WidgetText.weightLine(today, now: date(2026, 12, 3, 9), calendar: calendar), headline)
        let old = WidgetSnapshot.Weight(day: date(2026, 11, 30, 7), kg: 87.8, headline: headline)
        XCTAssertEqual(WidgetText.weightLine(old, now: date(2026, 12, 3, 9), calendar: calendar),
                       "Pesée du lun. 30 nov. : " + headline)
        let yesterday = WidgetSnapshot.Weight(day: date(2026, 12, 2, 7), kg: 87.8, headline: headline)
        XCTAssertEqual(WidgetText.weightLine(yesterday, now: date(2026, 12, 3, 9), calendar: calendar),
                       "Pesée d'hier : " + headline)
    }

    // MARK: - Reliquats de la relecture

    /// Un score incomplet d'hier n'est pas annoncé comme « aujourd'hui ».
    func test_siriReadiness_inconclusiveCarriesItsDay() {
        let inconclusive = WidgetSnapshot.Readiness(score: 60, label: "Forme moyenne", isConclusive: false)
        let today = WidgetText.siriReadiness(snapshot(generatedAt: date(2026, 12, 3, 7), readiness: inconclusive),
                                             now: date(2026, 12, 3, 9), calendar: calendar)
        XCTAssertEqual(today, "Pas assez de mesures pour un score de forme aujourd'hui.")
        let old = WidgetText.siriReadiness(snapshot(generatedAt: date(2026, 12, 2, 7), readiness: inconclusive),
                                           now: date(2026, 12, 3, 9), calendar: calendar)
        XCTAssertEqual(old, "Pas assez de mesures pour un score de forme hier.")
        let older = WidgetText.siriReadiness(snapshot(generatedAt: date(2026, 11, 30, 7), readiness: nil),
                                             now: date(2026, 12, 3, 9), calendar: calendar)
        XCTAssertEqual(older, "Pas assez de mesures pour un score de forme le lun. 30 nov.")
    }

    /// Bandeau de l'écran verrouillé : la forme n'est que celle du jour, la
    /// date affichée est donc celle de la nuit.
    func test_rectangularLines_dateIsTheNights() {
        let s = snapshot(generatedAt: date(2026, 12, 3, 7),
                         night: .init(night: date(2026, 11, 30, 23), asleepHours: 7.2, deepHours: 1.1,
                                      remHours: 1.6, coreHours: 4.5, score: 82))
        XCTAssertEqual(WidgetText.rectangularLines(s, now: date(2026, 12, 3, 9), calendar: calendar),
                       ["Forme 78", "Nuit \(SleepPhaseStyle.formatHours(7.2)) · 82",
                        WidgetText.nightLabel(for: date(2026, 11, 30, 23), now: date(2026, 12, 3, 9), calendar: calendar)])
        let noNight = snapshot(generatedAt: date(2026, 12, 2, 7))
        XCTAssertEqual(WidgetText.rectangularLines(noNight, now: date(2026, 12, 3, 9), calendar: calendar),
                       ["Forme —", "Nuit —"])
    }

    /// L'extension porte la version de l'app : sinon l'App Store refuse
    /// l'envoi, et une version figée trompe un rapport de plantage.
    func test_widgetExtension_sharesTheAppVersion() throws {
        let appex = try XCTUnwrap(Bundle.main.builtInPlugInsURL?.appendingPathComponent("HealthCheckWidgets.appex"))
        let widgets = try XCTUnwrap(Bundle(url: appex))
        for key in ["CFBundleShortVersionString", "CFBundleVersion"] {
            XCTAssertEqual(widgets.object(forInfoDictionaryKey: key) as? String,
                           Bundle.main.object(forInfoDictionaryKey: key) as? String, key)
        }
    }
}
