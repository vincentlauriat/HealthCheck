import XCTest
@testable import HealthCheck

final class SessionMatcherTests: XCTestCase {
    private func session(_ kind: SessionKind, km: Double = 0, minutes: Double? = nil) -> PlannedSession {
        PlannedSession(kind: kind, targetKm: km, targetMinutes: minutes,
                       targetClimbM: 0, hrRange: 120...150, note: "", rationale: "")
    }

    private func week(_ sessions: [PlannedSession]) -> PlannedWeek {
        PlannedWeek(monday: Date(timeIntervalSince1970: 0), role: .build,
                    targetKm: sessions.reduce(0) { $0 + $1.targetKm }, sessions: sessions)
    }

    private func run(km: Double? = nil, minutes: Double? = nil, offsetDays: Int = 0) -> Workout {
        let start = Date(timeIntervalSince1970: TimeInterval(offsetDays) * 86_400)
        let duration = minutes ?? 30
        return Workout(activityType: "HKWorkoutActivityTypeRunning", sourceName: "Watch",
                       duration: duration, durationUnit: "min", totalDistance: km,
                       totalDistanceUnit: km != nil ? "km" : nil, totalEnergyBurned: nil,
                       totalEnergyBurnedUnit: nil, startDate: start,
                       endDate: start.addingTimeInterval(duration * 60), routeFileName: nil)
    }

    func test_match_pairsLargestExecutedWithLargestTarget() {
        let w = week([session(.longRun, km: 8), session(.hills, km: 4), session(.baseEndurance, km: 3)])
        let p = SessionMatcher.match(week: w, executed: [run(km: 3.2), run(km: 8.1), run(km: 4.0)])
        XCTAssertEqual(p.matched.map(\.session.kind), [.longRun, .hills, .baseEndurance])
        XCTAssertEqual(p.matched.map { $0.executed?.totalDistance }, [8.1, 4.0, 3.2])
        XCTAssertTrue(p.matched.allSatisfy(\.isDone))
    }

    func test_match_belowSeventyPercentOfTarget_isNotDone() {
        let p = SessionMatcher.match(week: week([session(.longRun, km: 10)]), executed: [run(km: 6.9)])
        XCTAssertFalse(p.matched[0].isDone)
    }

    func test_match_exactlySeventyPercent_isDone() {
        let p = SessionMatcher.match(week: week([session(.longRun, km: 10)]), executed: [run(km: 7.0)])
        XCTAssertTrue(p.matched[0].isDone)
    }

    func test_match_extraRuns_areOffPlanButStillCountInExecutedKm() {
        let p = SessionMatcher.match(week: week([session(.longRun, km: 8)]),
                                     executed: [run(km: 8.0), run(km: 5.0)])
        XCTAssertEqual(p.offPlan.count, 1)
        XCTAssertEqual(p.executedKm, 13.0, accuracy: 0.001)
    }

    func test_match_noExecutedRuns_leavesEverythingUndone() {
        let p = SessionMatcher.match(week: week([session(.longRun, km: 8), session(.hills, km: 4)]),
                                     executed: [])
        XCTAssertTrue(p.matched.allSatisfy { !$0.isDone && $0.executed == nil })
        XCTAssertEqual(p.executedKm, 0)
    }

    func test_match_optionalSession_isDoneOnlyFromALeftoverRun() {
        let w = week([session(.longRun, km: 8), session(.optionalEasy, minutes: 30)])
        let without = SessionMatcher.match(week: w, executed: [run(km: 8.0)])
        XCTAssertFalse(without.matched.first { $0.session.kind == .optionalEasy }!.isDone)
        let with = SessionMatcher.match(week: w, executed: [run(km: 8.0), run(km: 4.0)])
        XCTAssertTrue(with.matched.first { $0.session.kind == .optionalEasy }!.isDone)
        XCTAssertTrue(with.offPlan.isEmpty)
    }

    func test_match_ignoresNonRunningWorkouts() {
        let ride = Workout(activityType: "HKWorkoutActivityTypeCycling", sourceName: "Watch",
                           duration: 60, durationUnit: "min", totalDistance: 30,
                           totalDistanceUnit: "km", totalEnergyBurned: nil,
                           totalEnergyBurnedUnit: nil, startDate: Date(timeIntervalSince1970: 0),
                           endDate: Date(timeIntervalSince1970: 3600), routeFileName: nil)
        let p = SessionMatcher.match(week: week([session(.longRun, km: 8)]), executed: [ride])
        XCTAssertFalse(p.matched[0].isDone)
        XCTAssertEqual(p.executedKm, 0)
    }

    func test_match_preservesTheWeeksSessionOrder() {
        // Declare sessions in order: baseEndurance (4.5), longRun (2.9), hills (4.1)
        // Distance order (descending): baseEndurance (4.5), hills (4.1), longRun (2.9)
        // This fixture FAILS if the implementation returns distance-sorted order.
        let w = week([session(.baseEndurance, km: 4.5), session(.longRun, km: 2.9), session(.hills, km: 4.1)])
        let p = SessionMatcher.match(week: w, executed: [run(km: 4.5), run(km: 4.1), run(km: 2.9)])

        // Assert returned order is DECLARED order, not distance-sorted order
        XCTAssertEqual(p.matched.map(\.session.kind), [.baseEndurance, .longRun, .hills])
        // Verify each session got the run its distance deserves
        XCTAssertEqual(p.matched[0].executed?.totalDistance, 4.5)  // baseEndurance gets largest
        XCTAssertEqual(p.matched[1].executed?.totalDistance, 2.9)  // longRun gets smallest
        XCTAssertEqual(p.matched[2].executed?.totalDistance, 4.1)  // hills gets middle
        XCTAssertTrue(p.matched.allSatisfy(\.isDone))
    }

    func test_match_exercisesDurationFallbackThroughMatcher() {
        // A workout with no distance recorded (old Strava row) should use
        // TrainingPlanner.distanceKm's fallback: duration / 7.0 minutes per km.
        // 35 minutes ÷ 7.0 = 5.0 km, which meets a 5.0 km target at ≥70% threshold.
        let p = SessionMatcher.match(week: week([session(.longRun, km: 5.0)]),
                                     executed: [run(minutes: 35)])
        XCTAssertTrue(p.matched[0].isDone)
        XCTAssertEqual(p.executedKm, 5.0, accuracy: 0.001)
    }

    // MARK: - Dénivelé

    private func hills(km: Double, climb: Double) -> PlannedSession {
        PlannedSession(kind: .hills, targetKm: km, targetMinutes: nil,
                       targetClimbM: climb, hrRange: 150...170, note: "", rationale: "")
    }

    private func run(km: Double, climb: Double?) -> Workout {
        let start = Date(timeIntervalSince1970: 0)
        return Workout(activityType: "HKWorkoutActivityTypeRunning", sourceName: "Watch",
                       duration: 40, durationUnit: "min", totalDistance: km, totalDistanceUnit: "km",
                       totalEnergyBurned: nil, totalEnergyBurnedUnit: nil, startDate: start,
                       endDate: start.addingTimeInterval(2400), routeFileName: nil,
                       elevationAscendedM: climb)
    }

    func test_climbCheck_reachedAtSeventyPercentOfTheTarget() {
        let p = SessionMatcher.match(week: week([hills(km: 6, climb: 300)]), executed: [run(km: 6, climb: 210)])
        XCTAssertEqual(p.matched[0].climbCheck, .reached(measuredM: 210))
    }

    func test_climbCheck_shortBelowSeventyPercent_butTheSessionStaysDone() {
        let p = SessionMatcher.match(week: week([hills(km: 6, climb: 300)]), executed: [run(km: 6, climb: 209)])
        XCTAssertEqual(p.matched[0].climbCheck, .short(measuredM: 209))
        XCTAssertTrue(p.matched[0].isDone, "le D+ ne change pas la règle de distance")
    }

    func test_climbCheck_unmeasuredWhenTheRunHasNoClimb() {
        let p = SessionMatcher.match(week: week([hills(km: 6, climb: 300)]), executed: [run(km: 6, climb: nil)])
        XCTAssertEqual(p.matched[0].climbCheck, .unmeasured)
    }

    func test_climbCheck_absentWithoutPrescribedClimbOrWithoutARun() {
        let flat = SessionMatcher.match(week: week([session(.longRun, km: 10)]), executed: [run(km: 10, climb: 50)])
        XCTAssertNil(flat.matched[0].climbCheck)
        let notRun = SessionMatcher.match(week: week([hills(km: 6, climb: 300)]), executed: [])
        XCTAssertNil(notRun.matched[0].climbCheck)
    }

    func test_executedClimb_sumsMatchedAndOffPlanRuns_andIsNilWhenNothingIsMeasured() {
        let measured = SessionMatcher.match(week: week([session(.longRun, km: 10)]),
                                            executed: [run(km: 10, climb: 120), run(km: 5, climb: 30)])
        XCTAssertEqual(measured.offPlan.count, 1)
        XCTAssertEqual(measured.executedClimbM, 150)

        let unknown = SessionMatcher.match(week: week([session(.longRun, km: 10)]),
                                           executed: [run(km: 10, climb: nil)])
        XCTAssertNil(unknown.executedClimbM, "« 0 m » affirmerait un plat qu'on ne connaît pas")
    }

    func test_requiredCounts_leaveTheOptionalSessionOut() {
        let p = SessionMatcher.match(week: week([session(.longRun, km: 8), session(.baseEndurance, km: 3),
                                                 session(.optionalEasy, minutes: 30)]),
                                     executed: [run(km: 8.0)])
        XCTAssertEqual(p.requiredCount, 2)
        XCTAssertEqual(p.requiredDoneCount, 1)
    }

    // MARK: - Bilan des semaines

    func test_review_coversStartedWeeksMostRecentFirst_andAssignsRunsToTheirWeek() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm"
        func day(_ s: String) -> Date { f.date(from: s + " 09:00")! }
        func weekOn(_ monday: String, role: WeekRole = .build) -> PlannedWeek {
            PlannedWeek(monday: calendar.startOfDay(for: day(monday)), role: role, targetKm: 10,
                        sessions: [session(.longRun, km: 10)])
        }
        func runOn(_ s: String, km: Double) -> Workout {
            Workout(activityType: "HKWorkoutActivityTypeRunning", sourceName: "Watch",
                    duration: 50, durationUnit: "min", totalDistance: km, totalDistanceUnit: "km",
                    totalEnergyBurned: nil, totalEnergyBurnedUnit: nil, startDate: day(s),
                    endDate: day(s).addingTimeInterval(3000), routeFileName: nil)
        }
        let closing = PlannedWeek(monday: calendar.startOfDay(for: day("2026-11-02")),
                                  role: .currentWeekClosing, targetKm: 0, sessions: [])
        let goal = RaceGoal(id: "g", name: "Course", raceDate: day("2026-12-20"), distanceKm: 10,
                            elevationGainM: 0, objective: .finishComfortable, createdAt: day("2026-11-07"))
        let plan = TrainingPlan(goal: goal,
                                weeks: [closing, weekOn("2026-11-09"), weekOn("2026-11-16"),
                                        weekOn("2026-11-23"), weekOn("2026-11-30")],
                                hrMax: 190, isMaintenance: false, anchorBaseKm: 10, rampFactor: 1.1,
                                volumeCapKm: 20)
        let history = [runOn("2026-11-15", km: 9), runOn("2026-11-16", km: 4), runOn("2026-11-24", km: 11)]

        let reviews = SessionMatcher.review(plan: plan, history: history, today: day("2026-11-25"),
                                            calendar: calendar)

        XCTAssertEqual(reviews.map(\.week.monday), [day("2026-11-23"), day("2026-11-16"), day("2026-11-09")]
            .map(calendar.startOfDay(for:)),
                       "semaine en cours comprise, semaines à venir et de clôture exclues")
        XCTAssertEqual(reviews.map(\.progress.executedKm), [11, 4, 9],
                       "le dimanche reste dans sa semaine, le lundi ouvre la suivante")
    }
}
