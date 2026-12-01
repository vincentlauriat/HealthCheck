import XCTest
@testable import HealthCheckCompanion

final class ChartReadoutTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }()

    private func date(_ day: Int, hour: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    func test_nearest_picksClosestPoint() {
        let points = [1, 3, 7].map { HoverPoint(date: date($0), value: Double($0)) }
        XCTAssertEqual(ChartReadout.nearest(to: date(4, hour: 10), in: points)?.date, date(3))
    }

    func test_nearest_tieGoesToEarlierPoint() {
        let early = HoverPoint(date: date(1), value: 1)
        let late = HoverPoint(date: date(3), value: 3)
        // Same result whatever the order of the input.
        XCTAssertEqual(ChartReadout.nearest(to: date(2), in: [early, late])?.date, date(1))
        XCTAssertEqual(ChartReadout.nearest(to: date(2), in: [late, early])?.date, date(1))
    }

    func test_nearest_emptyIsNil() {
        XCTAssertNil(ChartReadout.nearest(to: date(2), in: []))
    }
}
