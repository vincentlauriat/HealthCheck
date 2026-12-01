import SwiftUI

/// En-tête commun des écrans : la date du jour en petites capitales, puis le
/// verdict de l'écran. Sur un écran large, il remplace le grand titre de
/// navigation ; sans verdict, le nom de la section en tient lieu.
struct CompanionScreenHeader: View {
    let section: CompanionSection
    var verdict: String? = nil
    var tint: Color? = nil
    /// Ajoute à la date la fraîcheur de l'envoi au Mac (« Mac · il y a
    /// 2 heures »). L'Accueil seul la montre.
    var showsSyncStatus = false
    /// Remplace la date du jour quand l'écran parle d'un autre jour (le
    /// Sommeil montre la date de la nuit).
    var eyebrow: String? = nil

    @Environment(\.companionSyncStatus) private var syncStatus

    var body: some View {
        TimelineView(.everyMinute) { context in
            ScreenHeader(eyebrow: eyebrow ?? todayEyebrow(at: context.date),
                         title: verdict ?? section.title,
                         tint: tint)
        }
        // Repère des tests d'interface : l'écran est ouvert, quelle que soit
        // la date de la base ou la phrase du jour.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("screen.header.\(section.rawValue)")
    }

    private func todayEyebrow(at now: Date) -> String {
        let date = HCFormat.longDate(now)
        return showsSyncStatus ? "\(date) · \(syncStatus.text(relativeTo: now))" : date
    }
}
