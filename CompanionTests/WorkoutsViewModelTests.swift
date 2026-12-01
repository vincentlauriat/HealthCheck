import XCTest
@testable import HealthCheckCompanion

/// Premiers tests de `WorkoutsViewModel` — manque relevé dans le backlog du
/// 2026-08-24 et jamais comblé.
@MainActor
final class WorkoutsViewModelTests: XCTestCase {
    /// Horloge fixe à 20 h locale, comme les autres suites du Companion.
    private let fixedNow = Calendar.current
        .startOfDay(for: Date(timeIntervalSince1970: 1_756_000_000))
        .addingTimeInterval(20 * 3600)

    /// Un répertoire de traces vide : aucun `routeFileName` n'est posé par ces
    /// fixtures, donc `RouteStore` n'a rien à résoudre — jamais le répertoire
    /// par défaut, qui est celui de l'app.
    private func emptyRouteStore() -> RouteStore {
        RouteStore(directory: URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("routes-tests-\(UUID().uuidString)", isDirectory: true))
    }

    private func workout(daysAgo: Int, km: Double, minutes: Double, kcal: Double,
                         now: Date, calendar: Calendar) -> Workout {
        let start = calendar.date(byAdding: .day, value: -daysAgo, to: now)!
        return Workout(activityType: "HKWorkoutActivityTypeRunning", sourceName: "Watch",
                       duration: minutes, durationUnit: "min",
                       totalDistance: km, totalDistanceUnit: "km",
                       totalEnergyBurned: kcal, totalEnergyBurnedUnit: "kcal",
                       startDate: start, endDate: start.addingTimeInterval(minutes * 60),
                       routeFileName: nil)
    }

    /// Les nages de l'export Apple portent leur distance en mètres. La liste
    /// des séances affiche des kilomètres : sans conversion, un 1 500 m
    /// s'annoncerait « 1500,0 km ».
    func test_load_withASwimInMetres_reportsKilometres() throws {
        let store = try HealthStore(path: ":memory:")
        let calendar = Calendar.current
        let now = fixedNow
        let start = calendar.date(byAdding: .day, value: -1, to: now)!
        _ = try store.insertWorkouts([
            Workout(activityType: "HKWorkoutActivityTypeSwimming", sourceName: "Watch",
                    duration: 40, durationUnit: "min",
                    totalDistance: 1500, totalDistanceUnit: "m",
                    totalEnergyBurned: 300, totalEnergyBurnedUnit: "kcal",
                    startDate: start, endDate: start.addingTimeInterval(2400),
                    routeFileName: nil)
        ])

        let viewModel = WorkoutsViewModel(store: store, routeStore: emptyRouteStore(), now: { now })
        try viewModel.load()

        let swim = try XCTUnwrap(viewModel.recentWorkouts.first)
        XCTAssertEqual(swim.label, "Natation")
        XCTAssertEqual(try XCTUnwrap(swim.distanceKm), 1.5, accuracy: 0.0001)
    }

    func test_load_listsRecentWorkoutsMostRecentFirst() throws {
        let store = try HealthStore(path: ":memory:")
        let calendar = Calendar.current
        let now = fixedNow
        _ = try store.insertWorkouts([
            workout(daysAgo: 1, km: 8, minutes: 40, kcal: 500, now: now, calendar: calendar),
            workout(daysAgo: 5, km: 12, minutes: 65, kcal: 800, now: now, calendar: calendar)
        ])

        let viewModel = WorkoutsViewModel(store: store, routeStore: emptyRouteStore(), now: { now })
        try viewModel.load()

        XCTAssertEqual(viewModel.recentWorkouts.count, 2)
        let first = try XCTUnwrap(viewModel.recentWorkouts.first)
        XCTAssertEqual(first.distanceKm, 8, "la séance la plus récente vient en tête")
        XCTAssertEqual(first.minutes, 40)
        XCTAssertEqual(first.energyKcal, 500)
    }

    /// Une séance dont l'unité de durée n'est pas reconnue ne doit pas
    /// contribuer un nombre fabriqué : `minutes` reste `nil` et le total de la
    /// semaine l'ignore, plutôt que de compter la valeur brute comme des
    /// minutes.
    func test_load_withAnUnknownDurationUnit_reportsNoDurationRatherThanARawNumber() throws {
        let store = try HealthStore(path: ":memory:")
        let now = fixedNow
        // Une heure avant `now`, pas la veille : la séance est ainsi dans la
        // semaine courante quel que soit le premier jour de semaine de la
        // locale, sinon `thisWeekMinutes` vaudrait 0 pour la mauvaise raison.
        let start = now.addingTimeInterval(-3600)
        _ = try store.insertWorkouts([
            Workout(activityType: "HKWorkoutActivityTypeRunning", sourceName: "Watch",
                    duration: 3000, durationUnit: "furlongs",
                    totalDistance: 8, totalDistanceUnit: "km",
                    totalEnergyBurned: 500, totalEnergyBurnedUnit: "kcal",
                    startDate: start, endDate: start.addingTimeInterval(3000),
                    routeFileName: nil)
        ])

        let viewModel = WorkoutsViewModel(store: store, routeStore: emptyRouteStore(), now: { now })
        try viewModel.load()

        let first = try XCTUnwrap(viewModel.recentWorkouts.first)
        XCTAssertNil(first.minutes, "une unité non reconnue ne produit pas de durée")
        XCTAssertEqual(viewModel.thisWeekMinutes, 0,
                       "et elle ne contribue pas 3000 au total de la semaine")
    }

    /// La séance choisie est gardée en scène par son début : après un
    /// rechargement (rotation, pli, retour au premier plan), la même valeur
    /// doit retrouver la même séance — pas la plus récente à sa place.
    func test_selectedWorkout_resolvesAfterReload() throws {
        let store = try HealthStore(path: ":memory:")
        let calendar = Calendar.current
        let now = fixedNow
        _ = try store.insertWorkouts([
            workout(daysAgo: 1, km: 8, minutes: 40, kcal: 500, now: now, calendar: calendar),
            workout(daysAgo: 3, km: 10, minutes: 52, kcal: 650, now: now, calendar: calendar),
            workout(daysAgo: 5, km: 12, minutes: 65, kcal: 800, now: now, calendar: calendar)
        ])
        let viewModel = WorkoutsViewModel(store: store, routeStore: emptyRouteStore(), now: { now })
        try viewModel.load()

        let chosen = viewModel.recentWorkouts[1]
        let stored = chosen.startDate.timeIntervalSinceReferenceDate
        XCTAssertEqual(viewModel.workout(startingAt: stored), chosen)

        try viewModel.load()
        XCTAssertEqual(viewModel.workout(startingAt: stored), chosen)
        XCTAssertEqual(viewModel.workout(startingAt: stored)?.distanceKm, 10)
    }

    /// Rien de choisi, ou une séance sortie des 25 dernières : aucune séance,
    /// pour que l'écran large montre la vue d'ensemble.
    func test_selectedWorkout_nothingOrUnknownGivesNil() throws {
        let store = try HealthStore(path: ":memory:")
        let now = fixedNow
        _ = try store.insertWorkouts([
            workout(daysAgo: 1, km: 8, minutes: 40, kcal: 500, now: now, calendar: .current)
        ])
        let viewModel = WorkoutsViewModel(store: store, routeStore: emptyRouteStore(), now: { now })
        try viewModel.load()

        XCTAssertNil(viewModel.workout(startingAt: nil))
        XCTAssertNil(viewModel.workout(startingAt: 12_345))
    }

    func test_load_withNoWorkout_leavesEverythingEmptyWithoutThrowing() throws {
        let store = try HealthStore(path: ":memory:")
        let now = fixedNow

        let viewModel = WorkoutsViewModel(store: store, routeStore: emptyRouteStore(), now: { now })
        try viewModel.load()

        XCTAssertTrue(viewModel.hasLoaded)
        XCTAssertTrue(viewModel.recentWorkouts.isEmpty)
        XCTAssertEqual(viewModel.thisWeekCount, 0)
    }

    // MARK: - Groupement par semaine (liste de Séances)

    private func item(_ start: Date) -> WorkoutItem {
        WorkoutItem(label: "Course", startDate: start, minutes: 40, distanceKm: 8,
                    energyKcal: nil, averageHeartRate: nil, routeURL: nil)
    }

    /// Lundi 30 novembre 2026, 20 h, Paris : la semaine en cours, la
    /// précédente, puis les autres par leur lundi, dans l'ordre reçu.
    func test_weekGrouping_titlesThisWeekLastWeekThenMonday() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Paris"))
        calendar.firstWeekday = 2
        calendar.locale = Locale(identifier: "fr_FR")
        func date(_ month: Int, _ day: Int, _ hour: Int) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
        }
        let now = date(11, 30, 20)
        let workouts = [date(11, 30, 7), date(11, 28, 9), date(11, 24, 18), date(11, 12, 8)].map(item)

        let weeks = CompanionWorkoutWeek.grouping(workouts, now: now, calendar: calendar)

        XCTAssertEqual(weeks.map(\.title), ["Cette semaine", "Semaine dernière",
                                             "Semaine du \(HCFormat.shortDate(date(11, 9, 0)))"])
        XCTAssertEqual(weeks.map { $0.workouts.count }, [1, 2, 1])
        XCTAssertEqual(weeks[1].workouts.map(\.startDate), [date(11, 28, 9), date(11, 24, 18)])
    }
}
