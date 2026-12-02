import XCTest
@testable import HealthCheck

/// Ce que VoiceOver lit d'une série : jamais `Date()`, des dates fixes et des
/// formats passés en paramètre.
final class ChartSummaryTests: XCTestCase {
    private let base = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private func day(_ n: Int) -> Date { base.addingTimeInterval(Double(n) * 86_400) }
    private func label(_ date: Date) -> String { "J\(Int(date.timeIntervalSince(base) / 86_400))" }
    private func bpm(_ value: Double) -> String { "\(Int(value.rounded())) bpm" }

    private func summary(_ values: [Double]) -> String {
        ChartSummary.text(points: values.enumerated().map { HoverPoint(date: day($0.offset), value: $0.element) },
                          format: bpm, dateFormat: label)
    }

    func test_summary_givesPeriodExtremesLatestAndTrend() {
        XCTAssertEqual(summary([55, 52, 60, 58]),
                       "Du J0 au J3. Minimum 52 bpm le J1, maximum 60 bpm le J2. Dernière valeur 58 bpm, en hausse sur la période.")
    }

    func test_summary_readsPointsInDateOrder_whateverTheInputOrder() {
        let points = [HoverPoint(date: day(2), value: 50), HoverPoint(date: day(0), value: 60),
                      HoverPoint(date: day(1), value: 55)]
        XCTAssertEqual(ChartSummary.text(points: points, format: bpm, dateFormat: label),
                       "Du J0 au J2. Minimum 50 bpm le J2, maximum 60 bpm le J0. Dernière valeur 50 bpm, en baisse sur la période.")
    }

    func test_summary_onTies_namesTheFirstDayReached() {
        XCTAssertTrue(summary([54, 50, 50, 54]).contains("Minimum 50 bpm le J1"))
    }

    func test_trend_isStableUnderAThreePercentChange() {
        XCTAssertEqual(ChartSummary.trend(of: [HoverPoint(date: day(0), value: 100),
                                               HoverPoint(date: day(1), value: 102)]), .stable)
        XCTAssertEqual(ChartSummary.trend(of: [HoverPoint(date: day(0), value: 100),
                                               HoverPoint(date: day(1), value: 104)]), .rising)
        XCTAssertEqual(ChartSummary.trend(of: [HoverPoint(date: day(0), value: 100),
                                               HoverPoint(date: day(1), value: 96)]), .falling)
    }

    func test_summary_emptyAndSingleValue() {
        XCTAssertEqual(summary([]), "Aucune donnée.")
        XCTAssertEqual(summary([57]), "Une seule valeur : 57 bpm le J0.")
    }

    func test_descriptor_carriesTitleSummaryAndEveryPoint() {
        let points = [HoverPoint(date: day(0), value: 55), HoverPoint(date: day(1), value: 52)]
        let descriptor = SeriesChartDescriptor(title: "FC repos", points: points, format: bpm, dateFormat: label)
            .makeChartDescriptor()
        XCTAssertEqual(descriptor.title, "FC repos")
        XCTAssertEqual(descriptor.summary, ChartSummary.text(points: points, format: bpm, dateFormat: label))
        XCTAssertEqual(descriptor.series.first?.dataPoints.count, 2)
    }
}

final class ScatterSummaryTests: XCTestCase {
    func test_scatterLabel_namesBothAxesAndTheCount() {
        XCTAssertEqual(ChartSummary.scatterLabel(pointCount: 120, xLabel: "Sommeil (h)", yLabel: "FC repos (bpm)"),
                       "Nuage de 120 points : FC repos (bpm) en fonction de Sommeil (h).")
        XCTAssertEqual(ChartSummary.scatterLabel(pointCount: 1, xLabel: "x", yLabel: "y"),
                       "Nuage de 1 point : y en fonction de x.")
    }
}
