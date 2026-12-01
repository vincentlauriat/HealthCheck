import Foundation

/// Une semaine de la liste des séances, sur le Mac (`WorkoutList`) comme sur
/// l'iPhone (`CompanionWorkoutsView`).
struct WorkoutWeekSection: Identifiable, Equatable {
    let weekStart: Date
    let title: String
    let workouts: [WorkoutItem]

    var id: Date { weekStart }

    /// Les séances, déjà triées de la plus récente à la plus ancienne,
    /// groupées par semaine sans retrier. `now` et `calendar` sont des
    /// paramètres : le Mac passe l'instant et le calendrier courants,
    /// l'iPhone ceux de son view model, les tests des valeurs fixes.
    static func grouping(_ workouts: [WorkoutItem], now: Date, calendar: Calendar) -> [WorkoutWeekSection] {
        let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now)?.start
        let lastWeek = thisWeek.flatMap { calendar.date(byAdding: .weekOfYear, value: -1, to: $0) }

        var ordered: [Date] = []
        var byWeek: [Date: [WorkoutItem]] = [:]
        for workout in workouts {
            let weekStart = calendar.dateInterval(of: .weekOfYear, for: workout.startDate)?.start ?? workout.startDate
            if byWeek[weekStart] == nil { ordered.append(weekStart) }
            byWeek[weekStart, default: []].append(workout)
        }

        return ordered.map { weekStart in
            let title: String
            if weekStart == thisWeek {
                title = "Cette semaine"
            } else if weekStart == lastWeek {
                title = "Semaine dernière"
            } else {
                title = "Semaine du \(HCFormat.shortDate(weekStart))"
            }
            return WorkoutWeekSection(weekStart: weekStart, title: title, workouts: byWeek[weekStart] ?? [])
        }
    }
}

/// Formats des séances, partagés par la liste et le détail, sur le Mac comme
/// sur l'iPhone.
enum WorkoutFormat {
    /// « 12,4 km »
    static func distance(_ km: Double) -> String {
        km.formatted(.number.precision(.fractionLength(1))) + " km"
    }

    /// « 1 h 02 », « 45 min »
    static func duration(_ minutes: Double) -> String {
        PaceEngine.durationText(minutes: minutes)
    }

    /// « 18:30 »
    static func hour(_ date: Date) -> String {
        date.formatted(.dateTime.hour().minute().locale(HCFormat.locale))
    }

    /// Minutes par kilomètre. En dessous de 500 m l'allure dit surtout
    /// l'imprécision du GPS : on ne l'affiche pas.
    static func pace(_ workout: WorkoutItem) -> Double? {
        guard let distance = workout.distanceKm, distance >= 0.5,
              let minutes = workout.minutes, minutes > 0 else { return nil }
        return minutes / distance
    }
}
