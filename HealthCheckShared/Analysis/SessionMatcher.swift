import Foundation

/// Le D+ d'une séance qui en prescrit, comparé à ce que la montre a mesuré.
enum ClimbCheck: Equatable {
    /// Au moins 70 % du D+ prescrit, comme la règle de distance.
    case reached(measuredM: Double)
    case short(measuredM: Double)
    /// La sortie ne porte pas de D+ mesuré (tapis, montre sans baromètre,
    /// séance importée avant que le pipeline ne le lise).
    case unmeasured
}

struct MatchedSession: Equatable {
    let session: PlannedSession
    let executed: Workout?
    let isDone: Bool

    /// Vérification du dénivelé. `nil` quand la séance n'en prescrit pas ou
    /// qu'aucune sortie ne lui est appariée. Elle **ne change pas** `isDone`,
    /// qui reste fondé sur la distance : une côte courue sur un parcours un
    /// peu moins vallonné que prévu reste une séance faite, l'écran dit
    /// seulement ce qu'il a manqué.
    var climbCheck: ClimbCheck? {
        guard session.targetClimbM > 0, let run = executed else { return nil }
        guard let measured = run.elevationAscendedM else { return .unmeasured }
        return measured >= session.targetClimbM * SessionMatcher.climbDoneThreshold
            ? .reached(measuredM: measured)
            : .short(measuredM: measured)
    }
}

struct WeekProgress: Equatable {
    let matched: [MatchedSession]
    let offPlan: [Workout]
    let executedKm: Double

    /// D+ mesuré de toutes les sorties de la semaine, appariées ou non.
    /// `nil` si aucune n'en porte : « 0 m » affirmerait un plat qu'on ne
    /// connaît pas.
    var executedClimbM: Double? {
        let climbs = (matched.compactMap(\.executed) + offPlan).compactMap(\.elevationAscendedM)
        return climbs.isEmpty ? nil : climbs.reduce(0, +)
    }

    /// Séances prévues non optionnelles, et combien sont faites.
    var requiredCount: Int { matched.filter { !$0.session.isOptional }.count }
    var requiredDoneCount: Int { matched.filter { !$0.session.isOptional && $0.isDone }.count }
}

/// Une semaine du plan et ce qui y a été couru.
struct WeekReview: Equatable {
    let week: PlannedWeek
    let progress: WeekProgress
}

/// Rapproche les séances réellement courues des séances prévues. Rien
/// n'est persisté : le rapprochement est recalculé à chaque affichage,
/// donc il ne peut pas se désynchroniser de la réalité.
enum SessionMatcher {
    static let doneThreshold = 0.70
    static let climbDoneThreshold = 0.70

    /// Rapprochement de chaque semaine du plan déjà commencée, semaine en
    /// cours comprise, la plus récente d'abord. Les semaines sans cible (la
    /// semaine de clôture) n'ont rien à rapprocher et sont omises.
    static func review(plan: TrainingPlan, history: [Workout], today: Date,
                       calendar: Calendar) -> [WeekReview] {
        let currentMonday = TrainingPlanner.monday(of: today, calendar: calendar)
        let reviews = plan.weeks
            .filter { $0.monday <= currentMonday && !$0.sessions.isEmpty }
            .map { week in
                let weekEnd = calendar.date(byAdding: .day, value: 7, to: week.monday)!
                let executed = history.filter { $0.startDate >= week.monday && $0.startDate < weekEnd }
                return WeekReview(week: week, progress: match(week: week, executed: executed))
            }
        return Array(reviews.reversed())
    }

    static func match(week: PlannedWeek, executed: [Workout]) -> WeekProgress {
        let runs = executed.filter { $0.activityType == TrainingPlanner.runningActivityType }
        let executedKm = runs.reduce(0) { $0 + TrainingPlanner.distanceKm($1) }
        var pool = runs.sorted { TrainingPlanner.distanceKm($0) > TrainingPlanner.distanceKm($1) }

        var matched = Array<MatchedSession?>(repeating: nil, count: week.sessions.count)

        // D'abord les séances définies en distance, appariées par taille.
        let distanceIndexSessions = week.sessions.enumerated()
            .filter { $0.element.targetKm > 0 }
            .sorted { $0.element.targetKm > $1.element.targetKm }

        for (index, session) in distanceIndexSessions {
            let run = pool.isEmpty ? nil : pool.removeFirst()
            let done = run.map { TrainingPlanner.distanceKm($0) >= session.targetKm * doneThreshold } ?? false
            matched[index] = MatchedSession(session: session, executed: run, isDone: done)
        }

        // Les séances définies en durée ne prennent jamais un créneau dans
        // ce tri : elles se contentent d'une sortie restante s'il y en a une.
        let durationIndexSessions = week.sessions.enumerated()
            .filter { $0.element.targetKm <= 0 }

        for (index, session) in durationIndexSessions {
            let run = pool.isEmpty ? nil : pool.removeFirst()
            matched[index] = MatchedSession(session: session, executed: run, isDone: run != nil)
        }

        return WeekProgress(matched: matched.compactMap { $0 },
                            offPlan: pool, executedKm: executedKm)
    }
}
