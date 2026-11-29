import XCTest
@testable import HealthCheck

final class PaceEngineTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        c.firstWeekday = 2
        return c
    }()

    func date(_ day: String, _ time: String = "09:00") -> Date {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Europe/Paris")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: "\(day) \(time)")!
    }

    func run(_ day: String, km: Double?, minutes: Double, climb: Double? = nil,
             type: String = "HKWorkoutActivityTypeRunning", time: String = "09:00") -> Workout {
        Workout(activityType: type, sourceName: "Watch", duration: minutes, durationUnit: "min",
                totalDistance: km, totalDistanceUnit: km == nil ? nil : "km",
                totalEnergyBurned: nil, totalEnergyBurnedUnit: nil,
                startDate: date(day, time), endDate: date(day, time).addingTimeInterval(minutes * 60),
                routeFileName: nil, elevationAscendedM: climb)
    }

    func goal(km: Double = 21.1, climb: Double = 0, objective: RaceGoal.Objective = .targetTime,
              target: Double? = 110) -> RaceGoal {
        RaceGoal(id: "g", name: "Semi", raceDate: date("2027-03-01"), distanceKm: km,
                 elevationGainM: climb, objective: objective, createdAt: date("2026-11-01"),
                 targetTimeMinutes: target)
    }

    // MARK: - Référence

    /// La référence est le **meilleur** effort, pas la moyenne : un 10 km en
    /// 50 min bat un 5 km en 30 min (62,5 min sur 10 km par Riegel).
    func test_reference_isTheBestEffortRescaledToTenKm() throws {
        let history = [run("2026-11-10", km: 5, minutes: 30), run("2026-11-12", km: 10, minutes: 50)]
        let ref = try XCTUnwrap(PaceEngine.reference(history: history, today: date("2026-11-20"),
                                                     calendar: calendar))
        XCTAssertEqual(ref.tenKmEffortMinutes, 50, accuracy: 0.0001)
        XCTAssertEqual(ref.sourceDate, date("2026-11-12"))
        XCTAssertEqual(ref.qualifyingRunCount, 2)
        XCTAssertEqual(ref.pacePerKmEffort, 5, accuracy: 0.0001)
    }

    func test_reference_appliesRiegelToShorterRuns() throws {
        let ref = try XCTUnwrap(PaceEngine.reference(history: [run("2026-11-10", km: 5, minutes: 30)],
                                                     today: date("2026-11-20"), calendar: calendar))
        XCTAssertEqual(ref.tenKmEffortMinutes, 30 * pow(2, 1.06), accuracy: 0.0001)
    }

    /// 10 km en 55 min avec 200 m de D+ : 12 km-effort, soit 45,3 min sur
    /// 10 km-effort — meilleur que le 10 km plat en 50 min. Sans le D+
    /// mesuré, la même sortie vaudrait 55 min et ne serait pas retenue.
    func test_reference_countsMeasuredClimbAsEffort() throws {
        let flat = run("2026-11-12", km: 10, minutes: 50)
        let hilly = run("2026-11-14", km: 10, minutes: 55, climb: 200)
        let ref = try XCTUnwrap(PaceEngine.reference(history: [flat, hilly], today: date("2026-11-20"),
                                                     calendar: calendar))
        XCTAssertEqual(ref.tenKmEffortMinutes, 55 * pow(10.0 / 12.0, 1.06), accuracy: 0.0001)
        XCTAssertEqual(ref.sourceClimbM, 200)

        let unmeasured = run("2026-11-14", km: 10, minutes: 55)
        let flatRef = try XCTUnwrap(PaceEngine.reference(history: [flat, unmeasured],
                                                         today: date("2026-11-20"), calendar: calendar))
        XCTAssertEqual(flatRef.tenKmEffortMinutes, 50, accuracy: 0.0001)
    }

    func test_reference_ignoresShortRunsEstimatedDistancesOtherSportsAndAbsurdPaces() {
        let history = [
            run("2026-11-10", km: 2.9, minutes: 10),                     // trop courte
            run("2026-11-11", km: nil, minutes: 40),                     // distance estimée
            run("2026-11-12", km: 20, minutes: 40, type: "HKWorkoutActivityTypeCycling"),
            run("2026-11-13", km: 10, minutes: 20)                       // 2:00/km : erreur de GPS
        ]
        XCTAssertNil(PaceEngine.reference(history: history, today: date("2026-11-20"), calendar: calendar))
    }

    func test_reference_acceptsExactlyTheMinimumDistanceAndTheFastestPlausiblePace() throws {
        let atMinimum = run("2026-11-10", km: 3, minutes: 18)
        XCTAssertNotNil(PaceEngine.reference(history: [atMinimum], today: date("2026-11-20"), calendar: calendar))
        let atFastest = run("2026-11-10", km: 10, minutes: 25)
        XCTAssertNotNil(PaceEngine.reference(history: [atFastest], today: date("2026-11-20"), calendar: calendar))
    }

    /// Fenêtre de 90 jours, `today` compris, comme les autres lectures de charge.
    func test_reference_windowIsNinetyDaysIncludingToday() throws {
        let today = date("2026-11-20", "08:00")
        let lateToday = run("2026-11-20", km: 10, minutes: 50, time: "20:00")
        XCTAssertNotNil(PaceEngine.reference(history: [lateToday], today: today, calendar: calendar),
                        "une sortie plus tard dans la journée compte déjà")
        let tooOld = run("2026-08-22", km: 10, minutes: 50, time: "23:00")
        XCTAssertNil(PaceEngine.reference(history: [tooOld], today: today, calendar: calendar))
        let oldestKept = run("2026-08-23", km: 10, minutes: 50, time: "00:30")
        XCTAssertNotNil(PaceEngine.reference(history: [oldestKept], today: today, calendar: calendar))
    }

    // MARK: - Prédiction et verdict

    func test_predictedMinutes_usesTheRaceEffortDistance() throws {
        let ref = try XCTUnwrap(PaceEngine.reference(history: [run("2026-11-12", km: 10, minutes: 50)],
                                                     today: date("2026-11-20"), calendar: calendar))
        XCTAssertEqual(PaceEngine.predictedMinutes(reference: ref, effortKm: 21.1),
                       50 * pow(2.11, 1.06), accuracy: 0.0001)
    }

    func test_verdict_thresholdsAreThreePercentEitherSide() {
        XCTAssertEqual(PaceEngine.verdict(targetMinutes: 96.9, predictedMinutes: 100), .ambitious)
        XCTAssertEqual(PaceEngine.verdict(targetMinutes: 97, predictedMinutes: 100), .realistic)
        XCTAssertEqual(PaceEngine.verdict(targetMinutes: 103, predictedMinutes: 100), .realistic)
        XCTAssertEqual(PaceEngine.verdict(targetMinutes: 103.1, predictedMinutes: 100), .comfortable)
    }

    /// Un trail se prédit sur ses km-effort : 17 km et 650 m de D+ pèsent
    /// 23,5 km, et c'est sur eux que le temps visé est jugé.
    func test_guide_judgesATrailOnItsEffortDistance() throws {
        let history = [run("2026-11-12", km: 10, minutes: 50)]
        let trail = goal(km: 17, climb: 650, target: 115)
        let guide = try XCTUnwrap(PaceEngine.guide(goal: trail, history: history, today: date("2026-11-20"),
                                                   calendar: calendar))
        XCTAssertEqual(guide.predictedRaceMinutes, 50 * pow(2.35, 1.06), accuracy: 0.0001)
        XCTAssertEqual(guide.verdict, .ambitious, "115 min contre ~123,7 prévues")
        XCTAssertTrue(guide.isTrail)
        XCTAssertEqual(guide.targetRacePacePerKm, 115 / 17, accuracy: 0.0001)
    }

    func test_guide_isNilWithoutATimeObjective() {
        let history = [run("2026-11-12", km: 10, minutes: 50)]
        XCTAssertNil(PaceEngine.guide(goal: goal(objective: .finishComfortable, target: nil),
                                      history: history, today: date("2026-11-20"), calendar: calendar))
    }

    /// Sans sortie de référence, aucune allure n'est inventée.
    func test_guide_isNilWithoutAReferenceRun() {
        XCTAssertNil(PaceEngine.guide(goal: goal(), history: [], today: date("2026-11-20"), calendar: calendar))
    }

    // MARK: - Allures des séances

    /// Les allures découlent du niveau actuel, jamais du temps visé : deux
    /// objectifs très différents donnent les mêmes allures d'entraînement.
    func test_paceRanges_followTheReferenceNotTheTarget() throws {
        let history = [run("2026-11-12", km: 10, minutes: 50)]
        let fast = try XCTUnwrap(PaceEngine.guide(goal: goal(target: 90), history: history,
                                                  today: date("2026-11-20"), calendar: calendar))
        let slow = try XCTUnwrap(PaceEngine.guide(goal: goal(target: 140), history: history,
                                                  today: date("2026-11-20"), calendar: calendar))
        XCTAssertEqual(fast.paceRange(for: .longRun), slow.paceRange(for: .longRun))

        let longRun = try XCTUnwrap(fast.paceRange(for: .longRun))
        XCTAssertEqual(longRun.lowerBound, 6.0, accuracy: 0.0001)
        XCTAssertEqual(longRun.upperBound, 6.75, accuracy: 0.0001)
        let easy = try XCTUnwrap(fast.paceRange(for: .baseEndurance))
        XCTAssertEqual(easy.lowerBound, 6.25, accuracy: 0.0001)
        XCTAssertEqual(easy.upperBound, 7.0, accuracy: 0.0001)
        let intervals = try XCTUnwrap(fast.paceRange(for: .vo2MaxIntervals))
        XCTAssertEqual(intervals.lowerBound, 4.6, accuracy: 0.0001)
        XCTAssertEqual(intervals.upperBound, 4.85, accuracy: 0.0001)
    }

    func test_paceRanges_hillsAndRacesAreRunByFeel() throws {
        let guide = try XCTUnwrap(PaceEngine.guide(goal: goal(), history: [run("2026-11-12", km: 10, minutes: 50)],
                                                   today: date("2026-11-20"), calendar: calendar))
        XCTAssertNil(guide.paceRange(for: .hills))
        XCTAssertNil(guide.paceRange(for: .tuneUpRace))
    }

    // MARK: - Saisie et affichage

    func test_minutesFromDurationText_readsTheUsualForms() {
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "1:45"), 105)
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "1h45"), 105)
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "1 h 45"), 105)
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "2h"), 120)
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "1:45:30"), 105.5)
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "95"), 95)
        XCTAssertEqual(PaceEngine.minutes(fromDurationText: "52 min"), 52)
    }

    func test_minutesFromDurationText_refusesWhatIsNotATime() {
        XCTAssertNil(PaceEngine.minutes(fromDurationText: ""))
        XCTAssertNil(PaceEngine.minutes(fromDurationText: "abc"))
        XCTAssertNil(PaceEngine.minutes(fromDurationText: "1:75"), "75 minutes dans une heure")
        XCTAssertNil(PaceEngine.minutes(fromDurationText: "1:2:3:4"))
        XCTAssertNil(PaceEngine.minutes(fromDurationText: "0:00"))
    }

    func test_textFormatting() {
        XCTAssertEqual(PaceEngine.durationText(minutes: 105), "1 h 45")
        XCTAssertEqual(PaceEngine.durationText(minutes: 185), "3 h 05")
        XCTAssertEqual(PaceEngine.durationText(minutes: 52.4), "52 min")
        XCTAssertEqual(PaceEngine.durationFieldText(minutes: 105), "1:45")
        XCTAssertEqual(PaceEngine.paceText(minutesPerKm: 5.2), "5:12")
        XCTAssertEqual(PaceEngine.paceText(minutesPerKm: 4.0), "4:00")
        XCTAssertEqual(PaceEngine.paceRangeText(5.0...5.5), "5:00–5:30 /km")
    }
}
