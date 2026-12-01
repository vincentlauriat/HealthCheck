import SwiftUI

/// Teintes des phases de sommeil et format des durées, communs au Mac
/// (`SleepView`) et à l'iPhone (`CompanionSleepView`).
///
/// Les trois phases gardent leurs teintes historiques : ce sont des
/// identités de métrique, pas des jugements, donc pas des couleurs d'état.
enum SleepPhaseStyle {
#if os(macOS)
    static let deepColor = Color(red: 0.22, green: 0.20, blue: 0.65)
#else
    /// Sur iPhone, le profond a en plus une variante sombre : l'indigo du Mac
    /// disparaît sur un fond noir.
    static let deepColor = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.45, green: 0.43, blue: 0.95, alpha: 1)
            : UIColor(red: 0.22, green: 0.20, blue: 0.65, alpha: 1)
    })
#endif
    static let remColor = Color.purple
    static let coreColor = Color(red: 0.45, green: 0.62, blue: 0.95)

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
