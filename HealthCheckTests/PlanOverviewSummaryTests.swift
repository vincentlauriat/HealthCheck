import XCTest
@testable import HealthCheck

/// Ce que VoiceOver dit de la vue d'ensemble du plan, au lieu de parcourir
/// chaque barre : la série des kilomètres prévus (`ChartSummary`) et ce qui
/// a été couru sur les semaines commencées.
final class PlanOverviewSummaryTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func monday(_ day: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 3, day: day))!
    }

    private func week(_ day: Int, _ km: Double) -> PlannedWeek {
        PlannedWeek(monday: monday(day), role: .build, targetKm: km, sessions: [])
    }

    private func label(_ date: Date) -> String {
        "\(calendar.component(.day, from: date))/3"
    }

    func test_summary_readsThePlannedSeries_andWhatWasRunOnStartedWeeks() {
        let weeks = [week(2, 30), week(9, 35), week(16, 40), week(23, 25)]
        let text = PlanOverviewChart.accessibilitySummary(
            weeks: weeks, executedKm: [monday(2): 28, monday(9): 36.4],
            currentMonday: monday(9), dateFormat: label)
        XCTAssertEqual(text, "Plan de 4 semaines. Du 2/3 au 23/3. Minimum 25 km le 23/3, maximum 40 km le 16/3. "
                           + "Dernière valeur 25 km, en baisse sur la période. "
                           + "Couru 64 km sur 65 km prévus sur les 2 semaines commencées.")
    }

    /// Une semaine à venir n'a rien couru : elle n'entre pas dans le bilan,
    /// même si le dictionnaire en porte une valeur à zéro.
    func test_summary_ignoresWeeksNotYetStarted() {
        let weeks = [week(2, 30), week(9, 35)]
        let text = PlanOverviewChart.accessibilitySummary(
            weeks: weeks, executedKm: [monday(9): 0], currentMonday: monday(2), dateFormat: label)
        XCTAssertTrue(text.hasSuffix("Couru 0 km sur 30 km prévus sur la semaine commencée."), text)
    }

    func test_summary_beforeTheFirstWeek_saysNothingWasRun() {
        let weeks = [week(9, 35), week(16, 40)]
        let text = PlanOverviewChart.accessibilitySummary(
            weeks: weeks, executedKm: [:], currentMonday: monday(2), dateFormat: label)
        XCTAssertTrue(text.hasSuffix("Aucune semaine commencée."), text)
    }
}
