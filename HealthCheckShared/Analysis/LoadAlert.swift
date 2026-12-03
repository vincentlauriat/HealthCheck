import Foundation

/// Une alerte de charge, de poids ou de VO2max. Seule dans son fichier : les
/// widgets de l'iPhone la compilent (via `HCState.init(severity:)`) sans
/// embarquer le moniteur de charge et ses dépendances.
struct LoadAlert: Equatable {
    enum Severity: Equatable { case info, warning }
    let severity: Severity
    let message: String
}
