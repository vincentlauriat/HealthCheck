import XCTest

/// Ce que VoiceOver trouve sur un graphique daté : son nom et le résumé de
/// la série, portés par le graphique lui-même ; les marques gardent les
/// leurs.
final class ChartAccessibilityUITests: CompanionUITestCase {
    func testTrendsChartIsNamedAndSummarised() {
        launch(section: "trends")
        let chart = trendsChart("restingHeartRate")
        waitFor(chart, "Les Tendances n'ont pas chargé.")
        attachText("trends-chart-tree", chart.debugDescription)
        XCTAssertEqual(chart.label, "FC repos", "Le graphique ne porte pas le nom de sa série.")
        XCTAssertTrue((chart.value as? String)?.hasPrefix("Du ") == true,
                      "Le graphique n'a pas de résumé : \(String(describing: chart.value)).")
    }
}
