import XCTest
@testable import HealthCheck

/// Ce que VoiceOver dit d'un anneau : toujours le nom du score, jamais un
/// « Score 60 sur 100 » anonyme.
final class RingAccessibilityTests: XCTestCase {
    func test_scoreRing_namesItsScore() {
        XCTAssertEqual(ScoreRing.accessibilityText(label: "Score de sommeil", score: 59.6),
                       "Score de sommeil : 60 sur 100")
    }

    func test_progressRing_namesTheScoreBeingPrepared() {
        XCTAssertEqual(ProgressRing.accessibilityText(label: "Forme du jour", fraction: 0.35),
                       "Forme du jour : score en préparation, 35 % des données réunies")
    }
}
