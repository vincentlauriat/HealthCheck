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

    // MARK: - Corps : la phrase de tête

    private func trend(_ direction: WeightDirection, weeklyRate: Double) -> WeightTrend {
        WeightTrend(recentAverageKg: 87.8, priorAverageKg: 87.8 - 2 * weeklyRate,
                    weeklyRateKg: weeklyRate, direction: direction)
    }

    /// Tendance en hausse, mais −0,4 kg entre la première et la dernière
    /// pesée du mois : la phrase ne doit pas accoler les deux (« poids en
    /// hausse : −0,4 kg sur 30 jours »). Le chiffre est celui de la tendance.
    func test_headline_justifiesTheTrendWithItsOwnRate_notTheThirtyDayDelta() {
        let text = BodyHeadline.text(weightKg: 87.8, trend: trend(.gaining, weeklyRate: 0.13), delta30dKg: -0.4)
        XCTAssertTrue(text.contains("poids en hausse : +"), text)
        XCTAssertTrue(text.hasSuffix("kg par semaine."), text)
        XCTAssertFalse(text.contains("30 jours"), text)
        XCTAssertFalse(text.contains("\u{2212}"), text)
    }

    func test_headline_losingUsesTheTrueMinusSign() {
        let text = BodyHeadline.text(weightKg: 87.8, trend: trend(.losing, weeklyRate: -0.3), delta30dKg: 0.2)
        XCTAssertTrue(text.contains("poids en baisse : \u{2212}"), text)
    }

    func test_headline_stableGivesNoRate() {
        let text = BodyHeadline.text(weightKg: 87.8, trend: trend(.stable, weeklyRate: 0.04), delta30dKg: -0.6)
        XCTAssertTrue(text.hasSuffix("poids stable sur 4 semaines."), text)
    }

    /// Sans tendance (moins de 4 semaines de pesées), le delta reste la seule mesure.
    func test_headline_withoutATrendFallsBackOnTheThirtyDayDelta() {
        let text = BodyHeadline.text(weightKg: 87.8, trend: nil, delta30dKg: -0.4)
        XCTAssertTrue(text.hasSuffix("sur 30 jours."), text)
        XCTAssertTrue(text.contains("\u{2212}"), text)
    }

    /// −0,04 kg arrondi à une décimale : ni « −0,0 » ni « +0,0 ».
    func test_signedKg_roundedToZeroCarriesNoSign() {
        XCTAssertFalse(BodyHeadline.signedKg(-0.04, precision: 1).hasPrefix("\u{2212}"))
        XCTAssertFalse(BodyHeadline.signedKg(0.04, precision: 1).hasPrefix("+"))
        XCTAssertTrue(BodyHeadline.signedKg(-0.06, precision: 1).hasPrefix("\u{2212}"))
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
