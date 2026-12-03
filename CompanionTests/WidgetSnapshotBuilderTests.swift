import XCTest
@testable import HealthCheckCompanion

/// Du calcul de l'Accueil au résumé des widgets : les mêmes chiffres, la
/// même phrase de poids que l'écran Corps.
final class WidgetSnapshotBuilderTests: XCTestCase {
    private let generatedAt = Date(timeIntervalSinceReferenceDate: 800_000_000)

    private func home(readiness: ReadinessScore?, night: NightSummary? = nil, weight: TrendPoint? = nil,
                      trend: WeightTrend? = nil, delta30d: Double? = nil) -> CompanionHomeSnapshot {
        let empty = PeriodSummary(steps: 0, distanceKm: 0, activeEnergyKcal: 0, exerciseMinutes: 0, restingHeartRate: nil)
        return CompanionHomeSnapshot(
            wellness: WellnessOrchestrator.Result(
                readiness: readiness, vo2Trend: nil,
                loadAssessment: LoadAssessment(acuteKm: 0, chronicWeeklyKm: 0, acwr: nil, alerts: []),
                vo2MaxAlert: nil, hrDaily: [], sleepNights: []),
            today: empty, thisWeek: empty, lastWeek: nil, insights: [], weightAlert: nil, recentDays: [],
            lastNight: night, latestWeight: weight, weightTrend: trend, weightDelta30d: delta30d)
    }

    func test_make_copiesReadinessNightAndWeight() {
        let readiness = ReadinessScore(value: 77.6, label: "Bonne forme", components: [], measuredWeight: 0.2)
        let night = NightSummary(night: generatedAt, asleepHours: 7.2, deepHours: 1.1, remHours: 1.6,
                                 coreHours: 4.5, awakeCount: 2, score: 81.6)
        let weighing = TrendPoint(date: generatedAt, value: 87.8)
        let trend = WeightTrend(recentAverageKg: 87.8, priorAverageKg: 88.4, weeklyRateKg: -0.3, direction: .losing)

        let snapshot = WidgetSnapshotBuilder.make(
            from: home(readiness: readiness, night: night, weight: weighing, trend: trend, delta30d: -0.6),
            generatedAt: generatedAt, lastSync: nil)

        XCTAssertEqual(snapshot.version, WidgetSnapshot.currentVersion)
        XCTAssertEqual(snapshot.generatedAt, generatedAt)
        XCTAssertEqual(snapshot.readiness, .init(score: 78, label: "Bonne forme", isConclusive: readiness.isConclusive))
        XCTAssertEqual(snapshot.night?.score, 82)
        XCTAssertEqual(snapshot.night?.asleepHours, 7.2)
        XCTAssertEqual(snapshot.weight?.kg, 87.8)
        XCTAssertEqual(snapshot.weight?.headline, BodyHeadline.text(weightKg: 87.8, trend: trend, delta30dKg: -0.6))
    }

    func test_make_withoutWeighing_hasNoWeight() {
        XCTAssertNil(WidgetSnapshotBuilder.make(from: home(readiness: nil), generatedAt: generatedAt, lastSync: nil).weight)
    }

    func test_make_withoutReadiness_hasNoReadiness() {
        XCTAssertNil(WidgetSnapshotBuilder.make(from: home(readiness: nil), generatedAt: generatedAt, lastSync: nil).readiness)
    }

    func test_make_keepsTheLastSync() {
        let sync = generatedAt.addingTimeInterval(-3600)
        XCTAssertEqual(WidgetSnapshotBuilder.make(from: home(readiness: nil), generatedAt: generatedAt, lastSync: sync).lastSync, sync)
    }

    /// Une sieste de l'après-midi ouvre une « nuit » datée d'aujourd'hui dans
    /// `SleepScoreEngine` : ce n'est pas la dernière nuit.
    func test_lastNight_ignoresTodaysNap() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 3, hour: 18))!
        let night = NightSummary(night: calendar.date(from: DateComponents(year: 2026, month: 12, day: 2))!,
                                 asleepHours: 7.2, deepHours: 1, remHours: 1.5, coreHours: 4.7, awakeCount: 1, score: 82)
        let nap = NightSummary(night: calendar.date(from: DateComponents(year: 2026, month: 12, day: 3))!,
                               asleepHours: 0.7, deepHours: 0, remHours: 0, coreHours: 0.7, awakeCount: 0, score: 18)
        XCTAssertEqual(CompanionAdvisorViewModel.lastNight(in: [night, nap], today: today, calendar: calendar), night)
    }
}
