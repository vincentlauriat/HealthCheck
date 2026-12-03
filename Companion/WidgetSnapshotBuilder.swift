import Foundation

/// Du calcul de l'Accueil au résumé des widgets : rien de recalculé, les
/// chiffres de l'écran arrondis comme l'écran les affiche.
enum WidgetSnapshotBuilder {
    static func make(from home: CompanionHomeSnapshot, generatedAt: Date, lastSync: Date?) -> WidgetSnapshot {
        let readiness = home.wellness.readiness.map {
            WidgetSnapshot.Readiness(score: Int($0.value.rounded()), label: $0.label, isConclusive: $0.isConclusive)
        }
        let night = home.lastNight.map {
            WidgetSnapshot.Night(night: $0.night, asleepHours: $0.asleepHours, deepHours: $0.deepHours,
                                 remHours: $0.remHours, coreHours: $0.coreHours, score: Int($0.score.rounded()))
        }
        let weight = home.latestWeight.map {
            WidgetSnapshot.Weight(day: $0.date, kg: $0.value,
                                  headline: BodyHeadline.text(weightKg: $0.value, trend: home.weightTrend,
                                                              delta30dKg: home.weightDelta30d))
        }
        return WidgetSnapshot(version: WidgetSnapshot.currentVersion, generatedAt: generatedAt,
                              readiness: readiness, night: night, weight: weight, lastSync: lastSync)
    }
}
