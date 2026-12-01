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
}
