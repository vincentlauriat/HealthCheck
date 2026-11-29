import XCTest
@testable import HealthCheck

final class PeriodSummaryEngineTests: XCTestCase {
    private func record(type: String, value: Double, start: Date) -> HealthRecord {
        HealthRecord(type: type, sourceName: "Watch", device: nil, unit: nil, value: value,
                     startDate: start, endDate: start.addingTimeInterval(300), creationDate: start)
    }

    /// Une entrée par jour, du plus ancien au plus récent, un jour sans
    /// donnée comptant pour zéro : c'est ce qu'une sparkline attend.
    func test_lastDays_returnsOneSummaryPerDayOldestFirst() throws {
        let store = try HealthStore(path: ":memory:")
        let calendar = Calendar(identifier: .gregorian)
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 29, hour: 15))!
        let today = calendar.startOfDay(for: now)
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!

        _ = try store.insertRecords([
            record(type: "HKQuantityTypeIdentifierStepCount", value: 100, start: today.addingTimeInterval(3600)),
            record(type: "HKQuantityTypeIdentifierStepCount", value: 50, start: twoDaysAgo.addingTimeInterval(3600)),
            // La veille du premier jour : hors fenêtre, ne doit pas apparaître.
            record(type: "HKQuantityTypeIdentifierStepCount", value: 999,
                   start: calendar.date(byAdding: .day, value: -3, to: today)!.addingTimeInterval(3600))
        ])

        let days = try PeriodSummaryEngine.lastDays(
            count: 3, store: store, resolver: SourcePriorityResolver(priority: ["Watch", "iPhone"]),
            calendar: calendar, now: now
        )

        XCTAssertEqual(days.map(\.day), [twoDaysAgo, calendar.date(byAdding: .day, value: -1, to: today)!, today])
        XCTAssertEqual(days.map(\.summary.steps), [50, 0, 100])
    }
}
