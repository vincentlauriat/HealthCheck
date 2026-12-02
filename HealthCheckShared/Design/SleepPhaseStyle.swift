import SwiftUI

/// Teintes des phases de sommeil et format des durées, communs au Mac
/// (`SleepView`) et à l'iPhone (`CompanionSleepView`).
///
/// Les trois phases gardent leurs teintes historiques : ce sont des
/// identités de métrique, pas des jugements, donc pas des couleurs d'état.
/// Valeurs dans `HCColor.Sleep`, quatre variantes chacune.
enum SleepPhaseStyle {
    static let deepColor = HCColor.Sleep.deep
    static let remColor = HCColor.Sleep.rem
    static let coreColor = HCColor.Sleep.core

    /// L'ordre fixe celui de la légende des graphiques.
    static let phaseColors: KeyValuePairs<String, Color> = [
        "Profond": deepColor,
        "REM": remColor,
        "Léger": coreColor
    ]

    /// « 7 h 42 »
    static func formatHours(_ hours: Double) -> String {
        let totalMinutes = Int((hours * 60).rounded())
        return "\(totalMinutes / 60) h \(String(format: "%02d", totalMinutes % 60))"
    }
}
