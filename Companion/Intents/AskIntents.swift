import AppIntents

// Les trois questions à Siri. Elles lisent le résumé des widgets : réponse
// immédiate, sans ouvrir l'app, sans HealthKit ni réseau.

struct ReadinessQuestionIntent: AppIntent {
    static let title: LocalizedStringResource = "Score de forme"
    static let description = IntentDescription("Votre score de forme du jour.")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: WidgetText.siriReadiness(
            WidgetSnapshotStore.shared.read(), now: .now, calendar: .current)))
    }
}

struct NightQuestionIntent: AppIntent {
    static let title: LocalizedStringResource = "Dernière nuit"
    static let description = IntentDescription("La durée et le score de votre dernière nuit.")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: WidgetText.siriNight(
            WidgetSnapshotStore.shared.read(), now: .now, calendar: .current)))
    }
}

struct WeightQuestionIntent: AppIntent {
    static let title: LocalizedStringResource = "Poids"
    static let description = IntentDescription("Votre dernier poids et sa tendance.")
    static let openAppWhenRun = false

    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: IntentDialog(stringLiteral: WidgetText.siriWeight(
            WidgetSnapshotStore.shared.read(), now: .now, calendar: .current)))
    }
}
