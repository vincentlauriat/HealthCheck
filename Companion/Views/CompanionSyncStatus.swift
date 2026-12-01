import SwiftUI

/// Fraîcheur de l'envoi au Mac, affichée au pied de la barre latérale comme
/// le pied de barre de l'app Mac affiche celle de l'iPhone.
enum CompanionSyncStatus: Equatable {
    case unpaired
    case paired(lastSync: Date?)

    /// « Non appairé », « Mac · il y a 2 heures », « Mac · jamais synchronisé ».
    func text(relativeTo now: Date) -> String {
        switch self {
        case .unpaired:
            return "Non appairé"
        case .paired(nil):
            return "Mac · jamais synchronisé"
        case .paired(let date?):
            return "Mac · " + Self.relativeFormatter.localizedString(for: date, relativeTo: now)
        }
    }

    /// Mêmes seuils que la fraîcheur affichée par le Mac : bon sous 36 h,
    /// vigilance sous 4 jours, alerte au-delà.
    func state(relativeTo now: Date) -> HCState {
        switch self {
        case .unpaired:
            return .neutral
        case .paired(nil):
            return .caution
        case .paired(let date?):
            let age = now.timeIntervalSince(date)
            return age < 36 * 3600 ? .good : (age < 4 * 86_400 ? .caution : .alert)
        }
    }

    /// `HCFormat.relative` compare toujours à l'instant présent ; ici, la
    /// référence est un paramètre, ce qui rend le libellé testable.
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.locale = HCFormat.locale
        formatter.dateTimeStyle = .named
        return formatter
    }()
}

private struct CompanionSyncStatusKey: EnvironmentKey {
    static let defaultValue = CompanionSyncStatus.unpaired
}

extension EnvironmentValues {
    var companionSyncStatus: CompanionSyncStatus {
        get { self[CompanionSyncStatusKey.self] }
        set { self[CompanionSyncStatusKey.self] = newValue }
    }
}
