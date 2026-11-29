import Foundation

/// Le meilleur effort récent, ramené à un 10 km-effort : la référence dont
/// toutes les allures du plan découlent.
struct PaceReference: Equatable {
    /// Temps équivalent sur 10 km-effort, en minutes.
    let tenKmEffortMinutes: Double
    /// La sortie qui a fourni la référence.
    let sourceDate: Date
    let sourceDistanceKm: Double
    /// D+ mesuré de cette sortie ; `nil` s'il n'est pas connu (compté 0).
    let sourceClimbM: Double?
    /// Sorties de la fenêtre qui pouvaient servir de référence.
    let qualifyingRunCount: Int

    /// Allure de la référence, en minutes par km-effort : l'allure d'un
    /// 10 km plat couru à fond aujourd'hui.
    var pacePerKmEffort: Double { tenKmEffortMinutes / PaceEngine.referenceEffortKm }
}

/// Le temps visé, comparé à ce que les efforts récents laissent prévoir.
enum PaceVerdict: Equatable {
    /// Plus rapide que la prédiction de plus de 3 % : il faudra progresser.
    case ambitious
    /// À 3 % près de la prédiction.
    case realistic
    /// Plus lent que la prédiction de plus de 3 % : de la marge.
    case comfortable
}

/// Les allures d'un objectif chronométré : la prédiction, le verdict, et
/// une plage d'allure par type de séance.
struct PaceGuide: Equatable {
    let reference: PaceReference
    /// Temps prévu sur la course, à partir de la référence (km-effort).
    let predictedRaceMinutes: Double
    let targetRaceMinutes: Double
    let raceDistanceKm: Double
    let verdict: PaceVerdict
    /// Course à dénivelé : les allures du plan valent pour le plat, et
    /// l'allure de course se lit en km-effort.
    let isTrail: Bool

    /// Allure moyenne qu'il faut tenir le jour de la course, en min/km réel.
    var targetRacePacePerKm: Double { targetRaceMinutes / raceDistanceKm }

    /// Plage d'allure d'une séance, en min/km sur le plat, la plus rapide
    /// d'abord. `nil` pour les séances qui se courent à la sensation : les
    /// côtes (l'allure n'y veut rien dire) et la course de préparation
    /// (son intensité est au choix du coureur).
    func paceRange(for kind: SessionKind) -> ClosedRange<Double>? {
        guard let factors = PaceEngine.paceFactors(for: kind) else { return nil }
        let pace = reference.pacePerKmEffort
        return (pace * factors.lowerBound)...(pace * factors.upperBound)
    }
}

/// Allures cibles calculées sur les efforts récents. Pur et sans état, comme
/// les autres moteurs : `today` et `calendar` sont des paramètres.
///
/// Principe : on s'entraîne au niveau qu'on a, pas à celui qu'on vise. Les
/// allures des séances découlent donc du meilleur effort récent, jamais du
/// temps visé. Le temps visé ne sert qu'à dire s'il est réaliste et à donner
/// l'allure de course.
enum PaceEngine {
    /// Exposant de Riegel : `t2 = t1 × (d2 / d1)^1,06`.
    static let riegelExponent = 1.06
    static let lookbackDays = 90
    /// En dessous, une sortie dit plus de l'échauffement que du niveau.
    static let minimumRunKm = 3.0
    /// Plus rapide que 2:30/km sur une sortie entière : une erreur de GPS
    /// ou de saisie, pas un effort.
    static let fastestPlausiblePaceMinPerKm = 2.5
    static let referenceEffortKm = 10.0
    static let ambitiousRatio = 0.97
    static let comfortableRatio = 1.03

    /// Multiplicateurs de l'allure de référence (10 km-effort) par séance.
    static func paceFactors(for kind: SessionKind) -> ClosedRange<Double>? {
        switch kind {
        case .longRun: return 1.20...1.35
        case .baseEndurance, .optionalEasy, .legOpener: return 1.25...1.40
        case .vo2MaxIntervals: return 0.92...0.97
        case .hills, .tuneUpRace: return nil
        }
    }

    /// Distance-effort d'une sortie : distance **mesurée** plus 1 km par
    /// 100 m de D+ mesuré (D+ inconnu : compté 0). `nil` sans distance
    /// mesurée : l'estimation à 7:00/km du planificateur ne dit rien d'une
    /// allure, elle la suppose.
    static func effortKm(_ workout: Workout) -> Double? {
        guard let km = WorkoutStatsEngine.distanceKilometres(workout), km > 0 else { return nil }
        return km + (workout.elevationAscendedM ?? 0) / 100
    }

    /// Meilleur effort des 90 derniers jours, `today` compris, ramené à un
    /// 10 km-effort par la formule de Riegel. Le meilleur et non la moyenne :
    /// la plupart des sorties sont faciles par construction, leur moyenne
    /// sous-estimerait le niveau de tout coureur qui suit son plan.
    static func reference(history: [Workout], today: Date, calendar: Calendar) -> PaceReference? {
        let endExclusive = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: today))!
        let start = calendar.date(byAdding: .day, value: -lookbackDays, to: endExclusive)!
        var best: PaceReference?
        var count = 0
        for run in history where run.activityType == TrainingPlanner.runningActivityType
            && run.startDate >= start && run.startDate < endExclusive {
            guard let km = WorkoutStatsEngine.distanceKilometres(run), km >= minimumRunKm,
                  let effort = effortKm(run),
                  let minutes = WorkoutStatsEngine.durationMinutes(run), minutes > 0,
                  minutes / effort >= fastestPlausiblePaceMinPerKm
            else { continue }
            count += 1
            let tenKm = minutes * pow(referenceEffortKm / effort, riegelExponent)
            if best == nil || tenKm < best!.tenKmEffortMinutes {
                best = PaceReference(tenKmEffortMinutes: tenKm, sourceDate: run.startDate,
                                     sourceDistanceKm: km, sourceClimbM: run.elevationAscendedM,
                                     qualifyingRunCount: 0)
            }
        }
        guard let best else { return nil }
        return PaceReference(tenKmEffortMinutes: best.tenKmEffortMinutes, sourceDate: best.sourceDate,
                             sourceDistanceKm: best.sourceDistanceKm, sourceClimbM: best.sourceClimbM,
                             qualifyingRunCount: count)
    }

    /// Temps prévu sur `effortKm` à partir de la référence.
    static func predictedMinutes(reference: PaceReference, effortKm: Double) -> Double {
        reference.tenKmEffortMinutes * pow(effortKm / referenceEffortKm, riegelExponent)
    }

    static func verdict(targetMinutes: Double, predictedMinutes: Double) -> PaceVerdict {
        let ratio = targetMinutes / predictedMinutes
        if ratio < ambitiousRatio { return .ambitious }
        if ratio > comfortableRatio { return .comfortable }
        return .realistic
    }

    /// Le guide d'allures d'un objectif. `nil` si l'objectif n'est pas
    /// chronométré, ou si aucune sortie récente ne peut servir de référence :
    /// dans ce cas, pas d'allure inventée, le plan reste en zones cardiaques.
    static func guide(goal: RaceGoal, history: [Workout], today: Date,
                      calendar: Calendar) -> PaceGuide? {
        guard goal.objective == .targetTime, let target = goal.targetTimeMinutes,
              goal.distanceKm > 0,
              let reference = reference(history: history, today: today, calendar: calendar)
        else { return nil }
        let predicted = predictedMinutes(reference: reference, effortKm: goal.effortKm)
        return PaceGuide(reference: reference, predictedRaceMinutes: predicted,
                         targetRaceMinutes: target, raceDistanceKm: goal.distanceKm,
                         verdict: verdict(targetMinutes: target, predictedMinutes: predicted),
                         isTrail: goal.isTrail)
    }

    // MARK: - Saisie et affichage

    /// Lit un temps saisi : `1:45`, `1h45`, `1 h 45`, `1:45:30` ou un nombre
    /// seul de minutes (`95`). Renvoie des minutes, ou `nil` si la saisie
    /// n'est pas un temps : un champ mal rempli ne doit pas devenir un chrono.
    static func minutes(fromDurationText text: String) -> Double? {
        let cleaned = text.lowercased()
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: "min", with: "")
            .replacingOccurrences(of: "h", with: ":")
        let parts = cleaned.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard !parts.isEmpty, parts.count <= 3,
              parts.dropFirst().allSatisfy({ $0.count <= 2 }) else { return nil }
        // « 1h » : les minutes sont implicites.
        let filled = parts.count == 2 && parts[1].isEmpty ? [parts[0], "0"] : parts
        let numbers = filled.map { Int($0) }
        guard numbers.allSatisfy({ $0 != nil }) else { return nil }
        let values = numbers.map { $0! }
        guard values.dropFirst().allSatisfy({ $0 < 60 }) else { return nil }
        let total: Double
        switch values.count {
        case 1: total = Double(values[0])
        case 2: total = Double(values[0] * 60 + values[1])
        default: total = Double(values[0] * 60 + values[1]) + Double(values[2]) / 60
        }
        return total > 0 ? total : nil
    }

    /// « 1 h 45 », « 52 min », « 3 h 05 ».
    static func durationText(minutes: Double) -> String {
        let total = Int(minutes.rounded())
        let h = total / 60, m = total % 60
        if h == 0 { return "\(m) min" }
        return "\(h) h " + (m < 10 ? "0\(m)" : "\(m)")
    }

    /// Saisie équivalente à `durationText`, pour préremplir un champ : « 1:45 ».
    static func durationFieldText(minutes: Double) -> String {
        let total = Int(minutes.rounded())
        let m = total % 60
        return "\(total / 60):" + (m < 10 ? "0\(m)" : "\(m)")
    }

    /// Allure en « 5:12 » (min:s par km).
    static func paceText(minutesPerKm: Double) -> String {
        let totalSeconds = Int((minutesPerKm * 60).rounded())
        let s = totalSeconds % 60
        return "\(totalSeconds / 60):" + (s < 10 ? "0\(s)" : "\(s)")
    }

    /// « 5:12–5:50 /km ».
    static func paceRangeText(_ range: ClosedRange<Double>) -> String {
        paceText(minutesPerKm: range.lowerBound) + "–" + paceText(minutesPerKm: range.upperBound) + " /km"
    }
}
