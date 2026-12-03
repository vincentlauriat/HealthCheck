import AppIntents

/// Ce que le bouton du widget appelle. L'app y branche sa synchro au
/// démarrage ; l'extension ne le fait jamais.
@MainActor
enum SyncIntentBridge {
    static var handler: (() async -> Void)?

    static func run() async {
        await handler?()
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
        await SyncIntentBridge.run()
        return .result()
    }
}
