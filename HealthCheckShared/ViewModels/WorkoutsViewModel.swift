import Foundation

/// Séance enrichie pour l'affichage : libellé français, durée normalisée,
/// FC moyenne pendant la séance (agrégat SQL sur la FC continue).
struct WorkoutItem: Equatable {
    let label: String
    let startDate: Date
    /// `nil` quand l'export porte une unité de durée non reconnue — pas de
    /// nombre fabriqué à afficher.
    let minutes: Double?
    /// `nil` quand la séance n'a pas de distance, ou que son unité n'est
    /// pas reconnue — jamais un nombre dont on ignore l'échelle.
    let distanceKm: Double?
    let energyKcal: Double?
    let averageHeartRate: Double?
    /// URL locale de la trace GPX si elle a été copiée lors d'un import.
    let routeURL: URL?
}

@MainActor
final class WorkoutsViewModel: ObservableObject {
    @Published private(set) var recentWorkouts: [WorkoutItem] = []
    @Published private(set) var weeklyVolumes: [WeekVolume] = []
    @Published private(set) var thisWeekCount = 0
    @Published private(set) var thisWeekMinutes = 0.0
    @Published private(set) var thisWeekKcal = 0.0

    private let store: HealthStore
    private let routeStore: RouteStore
    /// Le calendrier et l'horloge des calculs, lisibles par les vues qui
    /// regroupent les séances par semaine : la même semaine que les totaux.
    let calendar: Calendar
    let now: () -> Date

    init(store: HealthStore, routeStore: RouteStore = RouteStore(), calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.store = store
        self.routeStore = routeStore
        self.calendar = calendar
        self.now = now
    }

    /// La séance gardée en scène, retrouvée par son début
    /// (`timeIntervalSinceReferenceDate`, deux séances ne commencent pas à la
    /// même seconde). `nil` quand rien n'est choisi ou que la séance n'est
    /// plus parmi les 25 dernières : l'écran montre alors la vue d'ensemble,
    /// jamais une autre séance à sa place.
    func workout(startingAt time: Double?) -> WorkoutItem? {
        guard let time else { return nil }
        return recentWorkouts.first { $0.startDate.timeIntervalSinceReferenceDate == time }
    }

    /// Vrai après le premier chargement — les vues ne rechargent pas à
    /// chaque passage de section, seulement via les onChange d'import/synchro.
    @Published private(set) var hasLoaded = false

    func load() throws {
        hasLoaded = true
        let end = now()
        guard let chartStart = calendar.date(byAdding: .weekOfYear, value: -12, to: end) else { return }
        let workouts = try store.workouts(from: chartStart, to: end)

        weeklyVolumes = WorkoutStatsEngine.weeklyVolumes(workouts, weeks: 12, now: end, calendar: calendar)

        if let weekStart = calendar.dateInterval(of: .weekOfYear, for: end)?.start {
            let thisWeek = workouts.filter { $0.startDate >= weekStart }
            thisWeekCount = thisWeek.count
            // Une séance à l'unité non reconnue contribue 0 au total plutôt
            // qu'une durée fabriquée.
            thisWeekMinutes = thisWeek.reduce(0) { $0 + (WorkoutStatsEngine.durationMinutes($1) ?? 0) }
            thisWeekKcal = thisWeek.reduce(0) { $0 + ($1.totalEnergyBurned ?? 0) }
        }

        // Les 25 dernières séances, FC moyenne calculée en SQL par séance —
        // 25 requêtes d'agrégat, jamais les échantillons en mémoire.
        recentWorkouts = try workouts.suffix(25).reversed().map { workout in
            WorkoutItem(
                label: WorkoutStatsEngine.label(for: workout.activityType),
                startDate: workout.startDate,
                minutes: WorkoutStatsEngine.durationMinutes(workout),
                distanceKm: WorkoutStatsEngine.distanceKilometres(workout),
                energyKcal: workout.totalEnergyBurned,
                averageHeartRate: try store.averageValue(
                    type: "HKQuantityTypeIdentifierHeartRate",
                    from: workout.startDate,
                    to: workout.endDate.addingTimeInterval(1)
                ),
                routeURL: workout.routeFileName.flatMap(routeStore.url(forRouteFileName:))
            )
        }
    }
}
