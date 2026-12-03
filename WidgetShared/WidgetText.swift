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

    /// « Synchro à 08:05 », « Synchro hier à 21:30 », « Synchro le mar. 1 déc. » :
    /// une heure fixe, juste entre deux rechargements du widget.
    static func syncLabel(_ lastSync: Date?, now: Date, calendar: Calendar) -> String {
        guard let lastSync else { return "Jamais synchronisé" }
        var time = Date.FormatStyle.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits)
        time.locale = locale
        time.calendar = calendar
        time.timeZone = calendar.timeZone
        switch dayLabel(for: lastSync, now: now, calendar: calendar) {
        case "aujourd'hui": return "Synchro à \(lastSync.formatted(time))"
        case "hier": return "Synchro hier à \(lastSync.formatted(time))"
        case let date: return "Synchro le \(date)"
        }
    }

    /// Le score de la jauge de l'écran verrouillé, qui n'a pas de place pour
    /// une date : seulement un score concluant calculé aujourd'hui.
    static func gaugeScore(_ snapshot: WidgetSnapshot?, now: Date, calendar: Calendar) -> Int? {
        guard let snapshot, let readiness = snapshot.readiness, readiness.isConclusive,
              calendar.isDate(snapshot.generatedAt, inSameDayAs: now) else { return nil }
        return readiness.score
    }

    /// La phrase de poids du widget, préfixée de son jour quand la pesée
    /// n'est pas d'aujourd'hui.
    static func weightLine(_ weight: WidgetSnapshot.Weight, now: Date, calendar: Calendar) -> String {
        switch dayLabel(for: weight.day, now: now, calendar: calendar) {
        case "aujourd'hui": return weight.headline
        case "hier": return "Pesée d'hier : \(weight.headline)"
        case let date: return "Pesée du \(date) : \(weight.headline)"
        }
    }

    // MARK: - Siri

    static func siriReadiness(_ snapshot: WidgetSnapshot?, now: Date, calendar: Calendar) -> String {
        guard let snapshot else { return placeholder }
        guard let readiness = snapshot.readiness, readiness.isConclusive else {
            let day = dayLabel(for: snapshot.generatedAt, now: now, calendar: calendar)
            let when = (day == "aujourd'hui" || day == "hier") ? day : "le " + day
            // « nov. » porte déjà son point : pas de « nov.. ».
            let sentence = "Pas assez de mesures pour un score de forme \(when)"
            return sentence.hasSuffix(".") ? sentence : sentence + "."
        }
        let value = "\(readiness.score) sur 100, \(readiness.label.lowercased(with: locale))"
        switch dayLabel(for: snapshot.generatedAt, now: now, calendar: calendar) {
        case "aujourd'hui": return "Votre forme du jour : \(value)."
        case "hier": return "Hier, votre forme était de \(value)."
        case let date: return "Le \(date), votre forme était de \(value)."
        }
    }

    /// Bandeau de l'écran verrouillé. La forme n'y figure que pour
    /// aujourd'hui (`gaugeScore`) ; la seule date est donc celle de la nuit.
    static func rectangularLines(_ snapshot: WidgetSnapshot, now: Date, calendar: Calendar) -> [String] {
        let form = gaugeScore(snapshot, now: now, calendar: calendar).map { "\($0)" } ?? "—"
        guard let night = snapshot.night else { return ["Forme \(form)", "Nuit —"] }
        return ["Forme \(form)",
                "Nuit \(SleepPhaseStyle.formatHours(night.asleepHours)) · \(night.score)",
                nightLabel(for: night.night, now: now, calendar: calendar)]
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
