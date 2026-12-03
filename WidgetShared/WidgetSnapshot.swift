import Foundation

/// Ce que l'app dépose pour les widgets et Siri : quelques chiffres déjà
/// calculés, jamais la base. Le widget dispose d'environ 30 Mo de mémoire,
/// la base de l'iPhone en pèse plus d'un gigaoctet.
struct WidgetSnapshot: Codable, Equatable {
    /// Change quand la forme du fichier change : un résumé d'une autre version
    /// de l'app est ignoré plutôt que lu de travers.
    static let currentVersion = 1

    struct Readiness: Codable, Equatable {
        let score: Int
        let label: String
        /// Faux quand trop peu du panier a été mesuré (`ReadinessScore.isConclusive`).
        let isConclusive: Bool
    }

    struct Night: Codable, Equatable {
        /// Début du jour du coucher (`NightSummary.night`).
        let night: Date
        let asleepHours: Double
        let deepHours: Double
        let remHours: Double
        let coreHours: Double
        let score: Int
    }

    struct Weight: Codable, Equatable {
        /// Jour de la dernière pesée.
        let day: Date
        let kg: Double
        /// `BodyHeadline.text`, la phrase de l'écran Corps.
        let headline: String
    }

    let version: Int
    /// Le moment du calcul : c'est la date du score de forme.
    let generatedAt: Date
    let readiness: Readiness?
    let night: Night?
    let weight: Weight?
    /// Dernier envoi réussi au Mac.
    var lastSync: Date?
}
