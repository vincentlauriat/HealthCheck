import Foundation

/// Couche de composition entre le store, les trois moteurs d'analyse
/// (`TrainingPlanner`, `SessionMatcher`, `TrainingLoadMonitor`) et l'écran.
/// Ne recalcule rien elle-même : elle lit l'objectif actif, rassemble
/// l'historique et la FC max, puis délègue tout le calcul aux moteurs —
/// ce qui garantit que le plan affiché est toujours celui que produirait
/// un appel direct à `TrainingPlanner.plan(...)` pour les mêmes entrées.
@MainActor
final class TrainingViewModel: ObservableObject {
    @Published private(set) var goal: RaceGoal?
    @Published private(set) var plan: TrainingPlan?
    @Published private(set) var progress: WeekProgress?
    @Published private(set) var assessment: LoadAssessment?
    @Published private(set) var vo2MaxStatus: VO2MaxStatus?
    /// Allures cibles, seulement pour un objectif chronométré qui dispose
    /// d'au moins une sortie récente servant de référence (`PaceEngine`).
    @Published private(set) var paceGuide: PaceGuide?
    /// Chaque semaine du plan déjà commencée, la plus récente d'abord, avec
    /// ce qui y a été couru (`SessionMatcher.review`).
    @Published private(set) var weekReviews: [WeekReview] = []
    /// FC moyenne de chaque sortie rapprochée, par date de début. Agrégat
    /// SQL par séance, jamais les échantillons en mémoire.
    @Published private(set) var averageHeartRates: [Date: Double] = [:]

    /// Toutes les courses encore à venir, la plus proche d'abord : la
    /// saison telle que l'écran la liste. Le plan prépare la course
    /// principale (`goal`) et intègre les courses de préparation qui la
    /// précèdent ; une course principale plus lointaine attend son tour.
    @Published private(set) var upcomingGoals: [RaceGoal] = []

    /// Vrai après le premier chargement — même sémantique que
    /// `WorkoutsViewModel.hasLoaded`.
    @Published private(set) var hasLoaded = false

    private let store: HealthStore
    /// Le calendrier et l'horloge des calculs, lisibles par les vues qui
    /// comptent les jours jusqu'à la course : le même « aujourd'hui ».
    let calendar: Calendar
    let now: () -> Date

    private static let historyWindowDays = 90
    /// Le repliage des cibles (§5.2bis) lit la charge des 28 jours qui
    /// précèdent la première semaine de construction.
    private static let foldLookbackDays = 28
    private static let hrMaxWindowDays = 180
    private static let heartRateType = "HKQuantityTypeIdentifierHeartRate"
    private static let defaultHRMax = 190.0
    private static let vo2LookbackDays = 120

    init(store: HealthStore, calendar: Calendar = .current, now: @escaping () -> Date = Date.init) {
        self.store = store
        self.calendar = calendar
        self.now = now
    }

    /// `readiness` est une entrée, pas quelque chose que cette vue calcule :
    /// le score de forme du jour est déjà publié par `DashboardViewModel`
    /// et l'appelant le transmet ici (voir tâche 7). Le reconstruire dans
    /// ce view model dupliquerait la logique de `DashboardViewModel.loadWellness()`.
    func load(readiness: ReadinessScore? = nil) throws {
        hasLoaded = true
        let end = now()
        let goals = try store.raceGoals()
        let activeGoal = RaceGoal.active(in: goals, today: end, calendar: calendar)
        goal = activeGoal
        upcomingGoals = RaceGoal.upcoming(in: goals, today: end, calendar: calendar)

        // La fenêtre d'historique est dérivée de l'objectif, pas d'une
        // constante (§5.2bis) : le repliage remonte à 28 jours avant la
        // première semaine de construction, et 90 jours fixes tronqueraient
        // silencieusement les premières semaines d'un plan de plus de neuf
        // semaines — cibles fausses, donc `peakVolume` faux, donc affûtage
        // cassé par une seconde route.
        let defaultStart = calendar.date(byAdding: .day, value: -Self.historyWindowDays, to: end)!
        var historyStart = defaultStart
        if let activeGoal {
            let firstMonday = TrainingPlanner.firstBuildMonday(goal: activeGoal, calendar: calendar)
            let foldStart = calendar.date(byAdding: .day, value: -Self.foldLookbackDays,
                                          to: firstMonday)!
            historyStart = min(defaultStart, foldStart)
        }
        let history = try store.workouts(from: historyStart, to: end)

        let vo2LookbackStart = calendar.date(byAdding: .day, value: -Self.vo2LookbackDays, to: end)!
        let vo2Records = try store.records(type: VO2MaxEngine.vo2MaxType, from: vo2LookbackStart, to: end)
        let vo2Trend = VO2MaxEngine.trend(records: vo2Records, today: end, calendar: calendar)
        let chronicKm = TrainingPlanner.chronicWeeklyKm(history: history, today: end, calendar: calendar)
        vo2MaxStatus = VO2MaxStatus(trend: vo2Trend,
                                    alert: VO2MaxEngine.stagnationAlert(trend: vo2Trend, chronicKm: chronicKm))

        // Sans objectif actif, le plan et la progression n'ont pas de sens,
        // mais le moniteur de charge, lui, reste pertinent : la branche
        // « sans plan » (alertes ACWR brutes) fonctionne comme un simple
        // suivi de charge entre deux courses — elle ne doit pas dépendre
        // d'un objectif pour s'exécuter.
        guard let activeGoal else {
            plan = nil
            progress = nil
            paceGuide = nil
            weekReviews = []
            averageHeartRates = [:]
            assessment = TrainingLoadMonitor.assess(history: history, plan: nil, readiness: readiness,
                                                     today: end, calendar: calendar)
            return
        }

        // Agrégat SQL indexé — jamais un join ni un chargement des
        // échantillons de FC continue (des millions de lignes).
        let hrMaxCutoff = calendar.date(byAdding: .day, value: -Self.hrMaxWindowDays, to: end)!
        let hrMax = (try? store.maxValue(type: Self.heartRateType, from: hrMaxCutoff, to: end))
            .flatMap { $0 } ?? Self.defaultHRMax

        let computedPlan = TrainingPlanner.plan(goal: activeGoal,
                                                 tuneUps: RaceGoal.tuneUps(for: activeGoal, in: goals),
                                                 history: history, hrMax: hrMax,
                                                 today: end, calendar: calendar)
        plan = computedPlan

        let currentMonday = TrainingPlanner.monday(of: end, calendar: calendar)
        if let currentWeek = computedPlan.weeks.first(where: { $0.monday == currentMonday }) {
            let weekEnd = calendar.date(byAdding: .day, value: 7, to: currentWeek.monday)!
            let executed = history.filter { $0.startDate >= currentWeek.monday && $0.startDate < weekEnd }
            progress = SessionMatcher.match(week: currentWeek, executed: executed)
        } else {
            progress = nil
        }

        assessment = TrainingLoadMonitor.assess(history: history, plan: computedPlan,
                                                readiness: readiness, today: end, calendar: calendar)

        paceGuide = PaceEngine.guide(goal: activeGoal, history: history, today: end, calendar: calendar)
        let reviews = SessionMatcher.review(plan: computedPlan, history: history, today: end,
                                            calendar: calendar)
        weekReviews = reviews
        var rates: [Date: Double] = [:]
        for review in reviews {
            for run in review.progress.matched.compactMap(\.executed) + review.progress.offPlan {
                // Une FC illisible n'empêche pas l'écran de s'afficher : la
                // ligne s'affiche simplement sans elle.
                if let bpm = try? store.averageValue(type: Self.heartRateType, from: run.startDate,
                                                     to: run.endDate.addingTimeInterval(1)) {
                    rates[run.startDate] = bpm
                }
            }
        }
        averageHeartRates = rates
    }

    /// `peakWeeklyKmOverride` : plafond hebdomadaire choisi par
    /// l'utilisateur, appliqué tel quel. `nil` (ou ≤ 0) : plafond calculé.
    func createGoal(name: String, raceDate: Date, distanceKm: Double, elevationGainM: Double,
                    priority: RaceGoal.Priority = .main, peakWeeklyKmOverride: Double? = nil,
                    targetTimeMinutes: Double? = nil) throws {
        let override = peakWeeklyKmOverride.flatMap { $0 > 0 ? $0 : nil }
        let targetTime = targetTimeMinutes.flatMap { $0 > 0 ? $0 : nil }
        let newGoal = RaceGoal(id: UUID().uuidString, name: name, raceDate: raceDate,
                               distanceKm: distanceKm, elevationGainM: elevationGainM,
                               objective: targetTime == nil ? .finishComfortable : .targetTime,
                               createdAt: now(),
                               priority: priority, peakWeeklyKmOverride: override,
                               targetTimeMinutes: targetTime)
        try store.saveRaceGoal(newGoal)
    }

    /// Modifie une course sur place. Contrairement à « supprimer puis
    /// recréer », l'`id` et surtout `createdAt` sont conservés : le plan
    /// reste ancré à la création (§5.2bis), la montée déjà courue reste
    /// acquise et seules les cibles à venir suivent les nouveaux réglages.
    func updateGoal(id: String, name: String, raceDate: Date, distanceKm: Double,
                    elevationGainM: Double, priority: RaceGoal.Priority,
                    peakWeeklyKmOverride: Double?, targetTimeMinutes: Double?) throws {
        guard let existing = try store.raceGoals().first(where: { $0.id == id }) else { return }
        let override = peakWeeklyKmOverride.flatMap { $0 > 0 ? $0 : nil }
        let targetTime = targetTimeMinutes.flatMap { $0 > 0 ? $0 : nil }
        try store.saveRaceGoal(existing.edited(
            name: name, raceDate: raceDate, distanceKm: distanceKm, elevationGainM: elevationGainM,
            priority: priority, peakWeeklyKmOverride: override,
            objective: targetTime == nil ? .finishComfortable : .targetTime,
            targetTimeMinutes: targetTime))
    }

    func deleteActiveGoal() throws {
        guard let goal else { return }
        try store.deleteRaceGoal(id: goal.id)
    }

    /// Retire une course de la saison, principale ou de préparation.
    func deleteGoal(id: String) throws {
        try store.deleteRaceGoal(id: id)
    }
}
