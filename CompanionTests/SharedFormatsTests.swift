import XCTest
@testable import HealthCheckCompanion

/// Les formats et seuils que l'iPhone partage désormais avec le Mac
/// (`HealthCheckShared`) : une seule définition, mêmes valeurs qu'avant.
final class SharedFormatsTests: XCTestCase {
    /// Bon strictement sous 36 h, vigilance strictement sous 4 jours, alerte
    /// au-delà — testé exactement aux seuils.
    func test_syncAge_boundariesAt36HoursAndFourDays() {
        XCTAssertEqual(HCState(syncAge: 0), .good)
        XCTAssertEqual(HCState(syncAge: 36 * 3600 - 1), .good)
        XCTAssertEqual(HCState(syncAge: 36 * 3600), .caution)
        XCTAssertEqual(HCState(syncAge: 4 * 86_400 - 1), .caution)
        XCTAssertEqual(HCState(syncAge: 4 * 86_400), .alert)
    }

    func test_sleepFormatHours_hoursAndZeroPaddedMinutes() {
        XCTAssertEqual(SleepPhaseStyle.formatHours(7.7), "7 h 42")
        XCTAssertEqual(SleepPhaseStyle.formatHours(8.0), "8 h 00")
        XCTAssertEqual(SleepPhaseStyle.formatHours(6.999), "7 h 00")
    }

    func test_sleepPhaseColors_keepTheLegendOrder() {
        XCTAssertEqual(SleepPhaseStyle.phaseColors.map(\.key), ["Profond", "REM", "Léger"])
    }

    /// Sous 500 m, pas d'allure.
    func test_workoutPace_hiddenBelowHalfAKilometre() {
        let start = Date(timeIntervalSinceReferenceDate: 800_000_000)
        let short = WorkoutItem(label: "Course", startDate: start, minutes: 5, distanceKm: 0.49,
                                energyKcal: nil, averageHeartRate: nil, routeURL: nil)
        let run = WorkoutItem(label: "Course", startDate: start, minutes: 50, distanceKm: 10,
                              energyKcal: nil, averageHeartRate: nil, routeURL: nil)
        XCTAssertNil(WorkoutFormat.pace(short))
        XCTAssertEqual(WorkoutFormat.pace(run), 5)
    }
}
