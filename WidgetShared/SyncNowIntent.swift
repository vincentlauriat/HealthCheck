import AppIntents

/// Ce que le bouton du widget appelle. L'app y branche sa synchro au
/// démarrage ; l'extension ne le fait jamais.
@MainActor
enum SyncIntentBridge {
    /// Rend vrai quand l'envoi au Mac a entièrement réussi.
    static var handler: (() async -> Bool)?

    static func run() async throws {
        guard let handler else { throw SyncIntentError.unavailable }
        guard await handler() else { throw SyncIntentError.failed }
    }
}

/// Ce que Siri dit quand le bouton n'a rien envoyé : jamais un faux succès.
enum SyncIntentError: Error, Equatable, CustomLocalizedStringResourceConvertible {
    /// L'action ne tourne pas dans l'app (extension, app non lancée).
    case unavailable
    /// Mac injoignable, envoi partiel, appairage à refaire, envoi déjà en cours.
    case failed

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .unavailable: return "Ouvrez HealthCheck pour synchroniser avec le Mac."
        case .failed: return "L'envoi au Mac n'a pas abouti. Ouvrez HealthCheck pour en voir la raison."
        }
    }
}

/// « Synchroniser » sur le widget Aujourd'hui. Compilé dans l'app et dans
/// l'extension. La conformité à `LiveActivityIntent` le fait exécuter dans
/// le processus de l'app (documentation Apple), là où vivent la base et
/// l'envoi au Mac. À vérifier sur l'appareil : l'app quittée, certains
/// développeurs constatent que l'action n'aboutit pas.
struct SyncNowIntent: AppIntent, LiveActivityIntent {
    static let title: LocalizedStringResource = "Synchroniser avec le Mac"
    static let description = IntentDescription("Envoie vos nouvelles données Santé à HealthCheck sur le Mac.")

    func perform() async throws -> some IntentResult {
        try await SyncIntentBridge.run()
        return .result()
    }
}
