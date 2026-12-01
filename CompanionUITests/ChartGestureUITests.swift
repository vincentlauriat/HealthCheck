import XCTest

/// Sur un graphique, un glissé vertical fait défiler l'écran ; un appui
/// maintenu puis un glissé horizontal lit les valeurs. Les deux, rapides
/// puis lents.
final class ChartGestureUITests: CompanionUITestCase {
    private var chart: XCUIElement { trendsChart("restingHeartRate") }
    /// Un repère sous le graphique : il remonte quand l'écran défile.
    private var below: XCUIElement { app.staticTexts["Poids"] }

    private func openTrends() {
        // Expose la dernière lecture : la bulle s'efface quand le doigt se lève.
        extraEnvironment = ["HC_UITEST_READOUT": "1"]
        launch(section: "trends")
        waitFor(chart, "Les Tendances n'ont pas chargé.")
        scrollToTop(showing: app.staticTexts["Séries"])
        XCTAssertTrue(isOnScreen(chart), "Le graphique n'est pas à l'écran au départ.")
    }

    func testFastVerticalSwipeOnChartScrolls() {
        openTrends()
        assertVerticalDragScrolls(from: chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)),
                                  velocity: .fast, "Le glissé rapide sur le graphique")
    }

    func testSlowVerticalDragOnChartScrolls() {
        openTrends()
        assertVerticalDragScrolls(from: chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)),
                                  velocity: .slow, "Le glissé lent sur le graphique")
    }

    // Témoins : les mêmes glissés, partis hors du graphique (sur l'en-tête
    // « Séries »). Sans eux, un échec des deux tests précédents pourrait
    // venir du geste simulé plutôt que du graphique.

    func testFastVerticalSwipeOffChartScrolls() {
        openTrends()
        assertVerticalDragScrolls(from: app.staticTexts["Séries"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                                  velocity: .fast, "Le glissé rapide hors graphique")
    }

    func testSlowVerticalDragOffChartScrolls() {
        openTrends()
        assertVerticalDragScrolls(from: app.staticTexts["Séries"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)),
                                  velocity: .slow, "Le glissé lent hors graphique")
    }

    private func assertVerticalDragScrolls(from start: XCUICoordinate, velocity: XCUIGestureVelocity, _ what: String) {
        let before = below.frame.minY
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -250)),
                    withVelocity: velocity, thenHoldForDuration: 0.1)
        Thread.sleep(forTimeInterval: 1.5)
        let dy = before - below.frame.minY
        // Une lecture ouverte dit que le graphique a pris le geste.
        let readout = app.staticTexts["chart.lastReadout"].exists
        XCTAssertGreaterThan(dy, 100, "\(what) n'a pas fait défiler l'écran (dy=\(dy), lecture=\(readout)).")
    }

    /// Appui maintenu au-delà de `ChartReadout.holdDuration` (0,3 s).
    private let hold: TimeInterval = 0.6

    func testHoldThenFastHorizontalDragShowsReadout() {
        openTrends()
        let before = below.frame.minY
        let start = chart.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let end = chart.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: hold, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.5)
        assertReadoutShown("rapide")
        XCTAssertEqual(below.frame.minY, before, accuracy: 2, "Le glissé horizontal a fait défiler l'écran.")
    }

    func testHoldThenSlowHorizontalDragShowsReadout() {
        openTrends()
        let before = below.frame.minY
        let start = chart.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.5))
        let end = chart.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: hold, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
        assertReadoutShown("lent")
        XCTAssertEqual(below.frame.minY, before, accuracy: 2, "Le glissé horizontal a fait défiler l'écran.")
    }

    /// Un simple toucher ne montre rien (pas de lecture « au tap »).
    func testTapShowsNoReadout() {
        openTrends()
        chart.tap()
        Thread.sleep(forTimeInterval: 1)
        XCTAssertFalse(app.staticTexts["chart.lastReadout"].exists, "Un toucher a ouvert la lecture.")
    }

    private func assertReadoutShown(_ kind: String) {
        let readout = app.staticTexts["chart.lastReadout"]
        snapshot("chart-readout-\(kind)")
        XCTAssertTrue(readout.waitForExistence(timeout: 3), "Le glissé horizontal \(kind) n'a pas montré la lecture.")
        attachText("chart-readout-\(kind)-value", readout.label)
    }
}
