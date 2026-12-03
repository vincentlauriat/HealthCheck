import Foundation

/// Tout ce que les widgets et Siri disent d'un résumé. Règle commune : un
/// chiffre ancien porte sa date, jamais « aujourd'hui ».
enum WidgetText {
    static let placeholder = "Ouvrez HealthCheck une première fois pour voir vos chiffres ici."

    private static let locale = Locale(identifier: "fr_FR")

    /// « aujourd'hui », « hier », sinon « lun. 30 nov. ».
    static func dayLabel(for date: Date, now: Date, calendar: Calendar) -> String {
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        if day == today { return "aujourd'hui" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), day == yesterday { return "hier" }
        return shortDate(date, calendar: calendar)
    }

    /// « cette nuit » quand on s'est réveillé aujourd'hui, sinon « nuit du lun. 30 nov. »
    /// (le jour du coucher).
    static func nightLabel(for night: Date, now: Date, calendar: Calendar) -> String {
        if let wake = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: night)),
           calendar.isDate(wake, inSameDayAs: now) {
            return "cette nuit"
        }
        return "nuit du " + shortDate(night, calendar: calendar)
    }

    private static func shortDate(_ date: Date, calendar: Calendar) -> String {
        var style = Date.FormatStyle.dateTime.weekday(.abbreviated).day().month(.abbreviated)
        style.locale = locale
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        return date.formatted(style)
    }

    /// Couleur d'état du score, neutre quand il n'est pas concluant.
    static func readinessTone(_ readiness: WidgetSnapshot.Readiness) -> HCState {
        readiness.isConclusive ? HCState(score: Double(readiness.score)) : .neutral
    }

    /// « Synchro il y a 2 h », pied du widget moyen.
    static func syncLabel(_ lastSync: Date?, now: Date) -> String {
        guard let lastSync else { return "Jamais synchronisé" }
        let minutes = Int(now.timeIntervalSince(lastSync) / 60)
        switch minutes {
        case ..<5: return "Synchro à l'instant"
        case ..<60: return "Synchro il y a \(minutes) min"
        case ..<(48 * 60): return "Synchro il y a \(minutes / 60) h"
        default: return "Synchro il y a \(minutes / (24 * 60)) j"
        }
    }

    // MARK: - Siri

    static func siriReadiness(_ snapshot: WidgetSnapshot?, now: Date, calendar: Calendar) -> String {
        guard let snapshot else { return placeholder }
        guard let readiness = snapshot.readiness, readiness.isConclusive else {
            return "Pas assez de mesures pour un score de forme aujourd'hui."
        }
        let value = "\(readiness.score) sur 100, \(readiness.label.lowercased(with: locale))"
        switch dayLabel(for: snapshot.generatedAt, now: now, calendar: calendar) {
        case "aujourd'hui": return "Votre forme du jour : \(value)."
        case "hier": return "Hier, votre forme était de \(value)."
        case let date: return "Le \(date), votre forme était de \(value)."
        }
    }

    static func siriNight(_ snapshot: WidgetSnapshot?, now: Date, calendar: Calendar) -> String {
        guard let snapshot else { return placeholder }
        guard let night = snapshot.night else { return "Aucune nuit enregistrée récemment." }
        let label = nightLabel(for: night.night, now: now, calendar: calendar)
        return "\(label.prefix(1).uppercased() + label.dropFirst()) : "
            + "\(SleepPhaseStyle.formatHours(night.asleepHours)) de sommeil, score \(night.score) sur 100."
    }

    static func siriWeight(_ snapshot: WidgetSnapshot?, now: Date, calendar: Calendar) -> String {
        guard let snapshot else { return placeholder }
        guard let weight = snapshot.weight else { return "Aucune pesée enregistrée ces 30 derniers jours." }
        let day = dayLabel(for: weight.day, now: now, calendar: calendar)
        let prefix = day == "aujourd'hui" ? "Pesée du jour" : "Dernière pesée, \(day)"
        return "\(prefix) : \(weight.headline)"
    }
}
