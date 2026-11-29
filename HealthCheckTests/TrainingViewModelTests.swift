import XCTest
@testable import HealthCheck

@MainActor
final class TrainingViewModelTests: XCTestCase {
    let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Paris")!
        c.firstWeekday = 2 // lundi
        return c
    }()

    func date(_ day: String, _ time: String = "09:00") -> Date {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = TimeZone(identifier: "Europe/Paris")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.date(from: "\(day) \(time)")!
    }

    func run(_ day: String, km: Double?, minutes: Double = 30) -> Workout {
        Workout(activityType: "HKWorkoutActivityTypeRunning", sourceName: "Watch",
                duration: minutes, durationUnit: "min",
                totalDistance: km, totalDistanceUnit: km == nil ? nil : "km",
                totalEnergyBurned: nil, totalEnergyBurnedUnit: nil,
                startDate: date(day), endDate: date(day).addingTimeInterval(minutes * 60),
                routeFileName: nil)
    }

    func hrRecord(_ day: String, value: Double) -> HealthRecord {
        HealthRecord(type: "HKQuantityTypeIdentifierHeartRate", sourceName: "Watch", device: nil,
                    unit: "count/min", value: value, startDate: date(day), endDate: date(day),
                    creationDate: date(day))
    }

    func vo2Record(_ day: String, value: Double) -> HealthRecord {
        HealthRecord(type: "HKQuantityTypeIdentifierVO2Max", sourceName: "Watch", device: nil,
                    unit: "mL/min·kg", value: value, startDate: date(day), endDate: date(day),
                    creationDate: date(day))
    }

    func goal(_ raceDay: String, km: Double = 17, climb: Double = 400,
              createdAt: String = "2026-08-01") -> RaceGoal {
        RaceGoal(id: "g1", name: "Paris-Versailles", raceDate: date(raceDay, "10:00"),
                 distanceKm: km, elevationGainM: climb,
                 objective: .finishComfortable, createdAt: date(createdAt))
    }

    // MARK: - État vide

    func test_load_withoutGoal_isEmptyStateAndHasLoaded() throws {
        let store = try HealthStore(path: ":memory:")
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertTrue(vm.hasLoaded)
        XCTAssertNil(vm.goal)
        XCTAssertNil(vm.plan)
        XCTAssertNil(vm.progress)
        // Pas d'objectif, mais le moniteur de charge tourne quand même —
        // il fonctionne comme un simple suivi entre deux courses.
        XCTAssertNotNil(vm.assessment)
        XCTAssertNil(vm.assessment?.acwr)
        XCTAssertEqual(vm.assessment?.acuteKm, 0)
        XCTAssertEqual(vm.assessment?.chronicWeeklyKm, 0)
        XCTAssertTrue(vm.assessment?.alerts.contains { $0.message.contains("Reprise en cours") } ?? false)
    }

    /// Carry-over de revue : sans objectif actif, `load` court-circuitait avant
    /// d'appeler `TrainingLoadMonitor.assess`, rendant la branche « sans plan »
    /// (alertes ACWR brutes) inatteignable depuis l'app bien que testée au
    /// niveau du moteur. Ce test pince cette branche via le view model.
    func test_load_withoutGoal_computesRawAcwrAssessment() throws {
        // Charge chronique = (5+5+5+20)/4 = 8.75 km/sem, juste au-dessus du
        // seuil meaningfulChronicKm (8.0) : c'est ce qui rend l'ACWR non-nil
        // ici sans dépendre du nombre de semaines actives. Un fixture plus
        // maigre ferait passer `meaningful` à faux et `acwr` à nil, faisant
        // échouer ce test sans pointer vers la bonne cause.
        let store = try HealthStore(path: ":memory:")
        try store.insertWorkouts([
            run("2026-07-29", km: 5.0),
            run("2026-08-05", km: 5.0),
            run("2026-08-12", km: 5.0),
            run("2026-08-20", km: 20.0)
        ])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertNil(vm.goal)
        XCTAssertNil(vm.plan)
        XCTAssertNotNil(vm.assessment?.acwr)
        XCTAssertTrue(vm.assessment?.alerts.contains { $0.message.contains("progressez trop vite") } ?? false)
    }

    /// Carry-over de revue : aucun test existant ne distinguait la fenêtre
    /// d'historique de 90 jours d'une fenêtre plus courte, puisque toutes les
    /// séances des fixtures tombent à quelques jours d'aujourd'hui. Ce test
    /// place une séance à J-25 — dans la fenêtre chronique de 28 jours que
    /// lisent `TrainingPlanner`/`TrainingLoadMonitor`, mais hors d'une
    /// fenêtre d'historique trop courte pour la couvrir — et vérifie qu'elle
    /// change bien le plan. (Aucune séance plus ancienne que 28 jours n'a
    /// d'effet observable : ni le planificateur ni le moniteur ne lisent
    /// au-delà de cette fenêtre glissante ; les 90 jours de marge du view
    /// model garantissent seulement de couvrir ces 28 jours, pas davantage.)
    func test_load_historyWindow_coversTheTwentyEightDayChronicWindow() throws {
        let today = date("2026-08-24") // lundi : la semaine en cours reçoit des cibles
        let g = goal("2026-09-27")

        let storeWith = try HealthStore(path: ":memory:")
        try storeWith.saveRaceGoal(g)
        try storeWith.insertWorkouts([run("2026-07-30", km: 40.0), run("2026-08-19", km: 3.0)])
        let vmWith = TrainingViewModel(store: storeWith, calendar: calendar, now: { today })
        try vmWith.load()

        let storeWithout = try HealthStore(path: ":memory:")
        try storeWithout.saveRaceGoal(g)
        try storeWithout.insertWorkouts([run("2026-08-19", km: 3.0)])
        let vmWithout = TrainingViewModel(store: storeWithout, calendar: calendar, now: { today })
        try vmWithout.load()

        XCTAssertNotEqual(vmWith.plan, vmWithout.plan)
    }

    /// La fenêtre d'historique est dérivée de l'objectif (§5.2bis), pas
    /// d'une constante : le repliage des cibles remonte à 28 jours avant la
    /// première semaine de construction. Ce fixture est le seul qui
    /// discrimine — l'objectif est créé le lundi 2026-04-20, soit 126 jours
    /// avant `today`, donc `firstBuildMonday − 28 j` (2026-03-23) tombe très
    /// au-delà de la fenêtre fixe de 90 jours (2026-05-26). L'assertion
    /// porte sur `weeks[0]` : sur un plan aussi long, les semaines mesurées
    /// suivantes valent 0 des deux côtés et ne distinguent rien.
    func test_load_historyWindow_reachesBackBeforeTheFirstBuildWeek() throws {
        let today = date("2026-08-24")
        let g = goal("2026-09-27", createdAt: "2026-04-20")
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(g)
        // 2026-04-05 : dans les 28 jours qui précèdent le 2026-04-20, mais
        // hors de la fenêtre de 90 jours qui se termine aujourd'hui.
        try store.insertWorkouts([run("2026-04-05", km: 60.0)])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { today })

        try vm.load()

        // 60 km sur les 28 jours → chronique 15 km/sem → 15 × 1,15 = 17,25.
        // Avec 90 jours fixes la sortie est invisible et la première semaine
        // retombe sur le plancher : 10 × 1,15 = 11,5.
        XCTAssertEqual(vm.plan?.weeks.first?.targetKm ?? 0, 17.25, accuracy: 0.05)
    }

    /// Un second objectif futur était chargé puis silencieusement jeté :
    /// `upcomingGoals` le publie pour que la vue puisse le nommer.
    func test_load_publishesEveryUpcomingGoalEarliestFirst() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-09-27"))
        let second = RaceGoal(id: "g2", name: "Marathon de Paris",
                              raceDate: date("2026-11-08", "10:00"), distanceKm: 42,
                              elevationGainM: 200, objective: .finishComfortable,
                              createdAt: date("2026-08-01"))
        try store.saveRaceGoal(second)
        // Course déjà passée : elle ne doit pas apparaître.
        try store.saveRaceGoal(RaceGoal(id: "g0", name: "Ancienne", raceDate: date("2026-07-01", "10:00"),
                                        distanceKm: 10, elevationGainM: 0,
                                        objective: .finishComfortable, createdAt: date("2026-06-01")))
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertEqual(vm.upcomingGoals.map(\.id), ["g1", "g2"])
        XCTAssertEqual(vm.goal?.id, "g1")
    }

    func test_load_pastGoalOnly_isEmptyState() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-08-01"))
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertNil(vm.goal)
        XCTAssertNil(vm.plan)
    }

    // MARK: - Création d'objectif

    func test_createGoal_thenLoad_producesAPlan() throws {
        let store = try HealthStore(path: ":memory:")
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.createGoal(name: "Paris-Versailles", raceDate: date("2026-09-27", "10:00"),
                          distanceKm: 17, elevationGainM: 400)
        try vm.load()

        XCTAssertEqual(vm.goal?.name, "Paris-Versailles")
        XCTAssertFalse(vm.plan?.weeks.isEmpty ?? true)
    }

    func test_deleteActiveGoal_returnsToTheEmptyState() throws {
        let store = try HealthStore(path: ":memory:")
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })
        try vm.createGoal(name: "Paris-Versailles", raceDate: date("2026-09-27", "10:00"),
                          distanceKm: 17, elevationGainM: 400)
        try vm.load()
        XCTAssertNotNil(vm.goal)

        try vm.deleteActiveGoal()
        try vm.load()

        XCTAssertNil(vm.goal)
        XCTAssertNil(vm.plan)
    }

    // MARK: - Composition, pas ré-implémentation

    func test_load_planMatchesEngineOutputForTheSameInputs() throws {
        let store = try HealthStore(path: ":memory:")
        let g = goal("2026-09-27")
        try store.saveRaceGoal(g)
        try store.insertWorkouts([run("2026-08-18", km: 5.0), run("2026-08-20", km: 6.0)])
        let today = date("2026-08-23")
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { today })

        try vm.load()

        let historyStart = calendar.date(byAdding: .day, value: -90, to: today)!
        let storedHistory = try store.workouts(from: historyStart, to: today)
        let hrMaxCutoff = calendar.date(byAdding: .day, value: -180, to: today)!
        let hrMax = (try? store.maxValue(type: "HKQuantityTypeIdentifierHeartRate", from: hrMaxCutoff, to: today))
            .flatMap { $0 } ?? 190
        let expected = TrainingPlanner.plan(goal: g, history: storedHistory, hrMax: hrMax,
                                            today: today, calendar: calendar)

        XCTAssertEqual(vm.plan, expected)
    }

    // MARK: - Progression réelle

    func test_load_progressReflectsExecutedRuns() throws {
        let store = try HealthStore(path: ":memory:")
        // Objectif créé le lundi 2026-08-17 : la semaine en cours est la
        // première semaine de construction du plan, donc elle porte des
        // cibles. (Avec un `createdAt` bien antérieur, les semaines déjà
        // écoulées sans la moindre sortie re-baseraient les cibles à zéro.)
        try store.saveRaceGoal(goal("2026-09-27", createdAt: "2026-08-17"))
        try store.insertWorkouts([run("2026-08-19", km: 15.0)])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-21") })

        try vm.load()

        let longRunMatch = vm.progress?.matched.first { $0.session.kind == .longRun }
        XCTAssertEqual(longRunMatch?.isDone, true)
        XCTAssertEqual(longRunMatch?.executed?.totalDistance, 15.0)
    }

    // MARK: - FC max

    func test_load_hrMax_usesTheIndexedAggregateWithinTheHundredEightyDayWindow() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-09-27"))
        let today = date("2026-08-23")
        try store.insertRecords([
            hrRecord("2026-08-01", value: 201),   // dans la fenêtre de 180 jours
            hrRecord("2026-01-01", value: 250)    // hors fenêtre : doit être ignoré
        ])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { today })

        try vm.load()

        XCTAssertEqual(vm.plan?.hrMax, 201)
    }

    // MARK: - Forme du jour

    func test_load_lowReadiness_producesTheDaySuggestion() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-09-27", createdAt: "2026-08-17"))
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-21") })

        try vm.load(readiness: ReadinessScore(value: 42, label: "Fatigue", components: []))

        XCTAssertTrue(vm.assessment?.alerts.contains { $0.message.contains("Forme du jour basse") } ?? false)
    }

    // MARK: - VO2max

    func test_load_vo2MaxStatus_computesTrendFromStoredRecords() throws {
        let store = try HealthStore(path: ":memory:")
        try store.insertRecords([
            vo2Record("2026-08-20", value: 43.0), // dans les 30 derniers jours (today = 2026-08-23)
            vo2Record("2026-06-20", value: 40.0)  // dans la fenêtre antérieure (30 à 120 jours avant)
        ])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertEqual(vm.vo2MaxStatus?.trend?.verdict, .rising)
        XCTAssertEqual(vm.vo2MaxStatus?.trend?.recentAverage ?? -1, 43.0, accuracy: 0.01)
    }

    func test_load_vo2MaxStatus_nilTrend_whenNoVo2Samples() throws {
        let store = try HealthStore(path: ":memory:")
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertNotNil(vm.vo2MaxStatus) // the status wrapper itself is always present
        XCTAssertNil(vm.vo2MaxStatus?.trend)
    }

    func test_load_vo2MaxStatus_populatedWithoutActiveGoal() throws {
        // Carry-over of the same regression the load-monitor already guards
        // against (test_load_withoutGoal_computesRawAcwrAssessment): the
        // no-goal branch must not skip vo2MaxStatus either.
        let store = try HealthStore(path: ":memory:")
        try store.insertRecords([
            vo2Record("2026-08-20", value: 43.0),
            vo2Record("2026-06-20", value: 40.0)
        ])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertNil(vm.goal)
        XCTAssertEqual(vm.vo2MaxStatus?.trend?.verdict, .rising)
    }

    func test_load_vo2MaxStatus_stagnationAlert_whenStableUnderSustainedLoad() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-09-27", createdAt: "2026-08-17"))
        // 4 × 10 km within the last 28 days → chronic 10 km/week, above the
        // 8.0 km/week meaningfulChronicKm threshold.
        try store.insertWorkouts([
            run("2026-08-01", km: 10.0), run("2026-08-08", km: 10.0),
            run("2026-08-15", km: 10.0), run("2026-08-22", km: 10.0)
        ])
        try store.insertRecords([
            vo2Record("2026-08-20", value: 41.0),
            vo2Record("2026-06-20", value: 40.5) // delta 0.5 → stable
        ])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-23") })

        try vm.load()

        XCTAssertEqual(vm.vo2MaxStatus?.trend?.verdict, .stable)
        XCTAssertEqual(vm.vo2MaxStatus?.alert?.severity, .info)
    }

    // MARK: - Modification sur place

    /// Le cœur de la modification : changer le plafond ne redémarre pas
    /// l'arc. La même course, recréée aujourd'hui, partirait d'une autre
    /// semaine ; modifiée, elle garde sa première semaine de construction.
    func test_updateGoal_keepsTheAnchorOfThePlan() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-10-25", createdAt: "2026-08-17"))
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-09-09") })
        try vm.load()
        let firstMondayBefore = vm.plan?.weeks.first?.monday

        try vm.updateGoal(id: "g1", name: "Paris-Versailles", raceDate: date("2026-10-25", "10:00"),
                          distanceKm: 17, elevationGainM: 400, priority: .main,
                          peakWeeklyKmOverride: 45, targetTimeMinutes: nil)
        try vm.load()

        XCTAssertEqual(vm.upcomingGoals.count, 1, "modifiée, pas dupliquée")
        XCTAssertEqual(vm.goal?.id, "g1")
        XCTAssertEqual(vm.goal?.createdAt, date("2026-08-17"))
        XCTAssertEqual(vm.goal?.peakWeeklyKmOverride, 45)
        XCTAssertEqual(vm.plan?.weeks.first?.monday, firstMondayBefore)
        XCTAssertEqual(vm.plan?.volumeCapKm, 45)
    }

    func test_updateGoal_withATime_switchesToATimeObjective_andBack() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-10-25", createdAt: "2026-08-17"))
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-09-09") })

        try vm.updateGoal(id: "g1", name: "Paris-Versailles", raceDate: date("2026-10-25", "10:00"),
                          distanceKm: 17, elevationGainM: 400, priority: .main,
                          peakWeeklyKmOverride: nil, targetTimeMinutes: 95)
        XCTAssertEqual(try store.raceGoals().first?.objective, .targetTime)
        XCTAssertEqual(try store.raceGoals().first?.targetTimeMinutes, 95)

        try vm.updateGoal(id: "g1", name: "Paris-Versailles", raceDate: date("2026-10-25", "10:00"),
                          distanceKm: 17, elevationGainM: 400, priority: .main,
                          peakWeeklyKmOverride: nil, targetTimeMinutes: nil)
        XCTAssertEqual(try store.raceGoals().first?.objective, .finishComfortable)
        XCTAssertNil(try store.raceGoals().first?.targetTimeMinutes)
    }

    // MARK: - Allures, bilan, FC des sorties

    func test_load_timeObjective_publishesAPaceGuide_comfortObjectiveDoesNot() throws {
        let store = try HealthStore(path: ":memory:")
        try store.insertWorkouts([run("2026-09-01", km: 10, minutes: 50)])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-09-09") })

        try vm.createGoal(name: "Paris-Versailles", raceDate: date("2026-10-25", "10:00"),
                          distanceKm: 17, elevationGainM: 400)
        try vm.load()
        XCTAssertNil(vm.paceGuide)

        let id = try XCTUnwrap(vm.goal?.id)
        try vm.updateGoal(id: id, name: "Paris-Versailles", raceDate: date("2026-10-25", "10:00"),
                          distanceKm: 17, elevationGainM: 400, priority: .main,
                          peakWeeklyKmOverride: nil, targetTimeMinutes: 95)
        try vm.load()
        XCTAssertEqual(vm.paceGuide?.targetRaceMinutes, 95)
        XCTAssertEqual(vm.paceGuide?.reference.tenKmEffortMinutes ?? 0, 50, accuracy: 0.0001)
    }

    func test_load_reviewsStartedWeeks_withTheAverageHeartRateOfEachRun() throws {
        let store = try HealthStore(path: ":memory:")
        try store.saveRaceGoal(goal("2026-10-25", createdAt: "2026-08-17"))
        let monday = run("2026-08-17", km: 8, minutes: 48)
        try store.insertWorkouts([monday, run("2026-08-26", km: 6, minutes: 36)])
        try store.insertRecords([
            HealthRecord(type: "HKQuantityTypeIdentifierHeartRate", sourceName: "Watch", device: nil,
                         unit: "count/min", value: 140, startDate: monday.startDate.addingTimeInterval(600),
                         endDate: monday.startDate.addingTimeInterval(600), creationDate: nil),
            HealthRecord(type: "HKQuantityTypeIdentifierHeartRate", sourceName: "Watch", device: nil,
                         unit: "count/min", value: 150, startDate: monday.startDate.addingTimeInterval(1200),
                         endDate: monday.startDate.addingTimeInterval(1200), creationDate: nil)
        ])
        let vm = TrainingViewModel(store: store, calendar: calendar, now: { self.date("2026-08-27") })

        try vm.load()

        XCTAssertEqual(vm.weekReviews.map(\.week.monday),
                       [date("2026-08-24", "00:00"), date("2026-08-17", "00:00")])
        XCTAssertEqual(vm.weekReviews.map(\.progress.executedKm), [6, 8])
        XCTAssertEqual(vm.averageHeartRates[monday.startDate] ?? 0, 145, accuracy: 0.001)
    }
}
