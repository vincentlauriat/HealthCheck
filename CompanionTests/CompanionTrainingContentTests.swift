import XCTest
@testable import HealthCheckCompanion

/// La colonne charge et VO₂max de l'Entraînement : une alerte VO₂max ne
/// doit jamais disparaître faute de charge calculée.
final class CompanionTrainingContentTests: XCTestCase {
    func test_loadColumn_vo2AlertWithoutLoadOrTrendStaysVisibleBesideTheEmptyState() {
        let content = TrainingContent.loadColumnContent(hasAssessment: false, hasVO2Trend: false, hasVO2Alert: true)
        XCTAssertTrue(content.vo2AlertOnly)
        XCTAssertTrue(content.emptyState)
        XCTAssertFalse(content.load)
        XCTAssertFalse(content.vo2Card)
    }

    func test_loadColumn_nothingMeasuredShowsOnlyTheEmptyState() {
        XCTAssertEqual(TrainingContent.loadColumnContent(hasAssessment: false, hasVO2Trend: false, hasVO2Alert: false),
                       .init(load: false, vo2Card: false, vo2AlertOnly: false, emptyState: true))
    }

    /// Avec une tendance, l'alerte vit dans la carte VO₂max, pas à part.
    func test_loadColumn_trendCarriesItsAlertInTheCard() {
        XCTAssertEqual(TrainingContent.loadColumnContent(hasAssessment: true, hasVO2Trend: true, hasVO2Alert: true),
                       .init(load: true, vo2Card: true, vo2AlertOnly: false, emptyState: false))
    }

    // MARK: - Compte à rebours

    private var paris: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        paris.date(from: DateComponents(year: 2025, month: 6, day: day, hour: hour, minute: minute))!
    }

    /// Des jours calendaires, pas des tranches de 24 h : à 23 h 30, une
    /// course le lendemain à 7 h est « demain », pas « aujourd'hui ».
    func test_daysToRace_countsCalendarDaysFromTheInjectedClock() {
        let now = date(10, 23, 30)
        XCTAssertEqual(TrainingContent.daysToRace(date(11, 7), now: now, calendar: paris), 1)
        XCTAssertEqual(TrainingContent.daysToRace(date(10, 9), now: now, calendar: paris), 0)
        XCTAssertEqual(TrainingContent.daysToRace(date(9, 9), now: now, calendar: paris), -1)
        XCTAssertEqual(TrainingContent.daysToRace(date(24, 9), now: now, calendar: paris), 14)
    }

    /// L'écran lit l'horloge et le calendrier du view model, pas ceux du
    /// système.
    @MainActor
    func test_daysToRace_usesTheViewModelClock() throws {
        let now = date(10, 23, 30)
        let viewModel = TrainingViewModel(store: try HealthStore(path: ":memory:"), calendar: paris, now: { now })
        XCTAssertEqual(TrainingContent.daysToRace(date(11, 7), now: viewModel.now(), calendar: viewModel.calendar), 1)
    }
}
