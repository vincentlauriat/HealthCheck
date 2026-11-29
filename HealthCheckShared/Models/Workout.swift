import Foundation

struct Workout: Equatable {
    let activityType: String
    let sourceName: String
    let duration: Double
    let durationUnit: String
    let totalDistance: Double?
    let totalDistanceUnit: String?
    let totalEnergyBurned: Double?
    let totalEnergyBurnedUnit: String?
    let startDate: Date
    let endDate: Date
    let routeFileName: String?
    /// Dénivelé positif mesuré pendant la séance, en mètres. Lu sur la
    /// métadonnée `HKElevationAscended` (export Apple ou HealthKit) ; `nil`
    /// quand la séance n'en porte pas (tapis, montre sans baromètre, séance
    /// importée avant que le pipeline ne sache le lire). Hors de la clé de
    /// dédoublonnage, comme la distance : un réimport complète la ligne
    /// existante au lieu d'en créer une seconde.
    var elevationAscendedM: Double? = nil

    var dedupKey: String {
        DedupKey.digest([
            activityType,
            sourceName,
            DedupKey.rounded(duration),
            DedupKey.second(startDate),
            DedupKey.second(endDate)
        ])
    }
}
