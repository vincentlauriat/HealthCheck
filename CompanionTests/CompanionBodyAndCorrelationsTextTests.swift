import XCTest
@testable import HealthCheckCompanion

/// Ce que les écrans Corps et Corrélations affichent d'un chiffre : la
/// couleur d'une variation de poids, le signe d'un coefficient.
final class CompanionBodyAndCorrelationsTextTests: XCTestCase {
    // MARK: - Corps : variation de poids

    /// Sans objectif, ni la hausse ni la baisse ne sont jugées.
    func test_deltaTone_withoutAGoalIsNeutralBothWays() {
        XCTAssertEqual(BodyContent.deltaTone(delta: 1.2, latestKg: 88, targetKg: nil), .neutral)
        XCTAssertEqual(BodyContent.deltaTone(delta: -1.2, latestKg: 88, targetKg: nil), .neutral)
    }

    /// Objectif 84 kg : perdre rapproche, prendre éloigne.
    func test_deltaTone_withAGoalBelowJudgesByTheDistanceToTheTarget() {
        XCTAssertEqual(BodyContent.deltaTone(delta: -0.4, latestKg: 87.8, targetKg: 84), .towardGoal)
        XCTAssertEqual(BodyContent.deltaTone(delta: 0.4, latestKg: 87.8, targetKg: 84), .awayFromGoal)
    }

    /// Objectif au-dessus (prise de masse) : prendre rapproche.
    func test_deltaTone_withAGoalAboveTakesGainAsProgress() {
        XCTAssertEqual(BodyContent.deltaTone(delta: 0.5, latestKg: 70, targetKg: 75), .towardGoal)
        XCTAssertEqual(BodyContent.deltaTone(delta: -0.5, latestKg: 70, targetKg: 75), .awayFromGoal)
    }

    /// ±0,0 kg à l'affichage : ni couleur ni flèche, objectif ou pas.
    func test_deltaTone_belowFiftyGramsIsUnchanged() {
        XCTAssertEqual(BodyContent.deltaTone(delta: 0.04, latestKg: 87.8, targetKg: 84), .unchanged)
        XCTAssertEqual(BodyContent.deltaTone(delta: -0.04, latestKg: 87.8, targetKg: nil), .unchanged)
        XCTAssertEqual(BodyContent.deltaTone(delta: 0.05, latestKg: 87.8, targetKg: nil), .neutral)
    }

    // MARK: - Corrélations : signe de r

    func test_signedR_usesTheTrueMinusSign() {
        XCTAssertTrue(CorrelationsContent.signedR(-0.14).hasPrefix("\u{2212}"))
        XCTAssertTrue(CorrelationsContent.signedR(0.06).hasPrefix("+"))
    }

    /// La lecture du view model et la jauge portent le même signe moins.
    func test_displayReading_matchesTheMeterMinusSign() {
        XCTAssertEqual(CorrelationsContent.displayReading("Aucun lien mesurable sur 24 jours (r = -0,14)."),
                       "Aucun lien mesurable sur 24 jours (r = \u{2212}0,14).")
        XCTAssertEqual(CorrelationsContent.displayReading("Corrélation positive faible (r = 0,21, 40 jours)."),
                       "Corrélation positive faible (r = 0,21, 40 jours).")
    }
}
