import AppIntents

/// Les questions proposées à Siri et dans l'app Raccourcis. « HealthCheck »
/// est déclaré comme autre nom de l'app (`INAlternativeAppNames`) : son nom
/// affiché est « HealthCheck Companion ».
struct HealthCheckShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: ReadinessQuestionIntent(),
                    phrases: ["Quel est mon score de forme dans \(.applicationName)",
                              "Ma forme du jour dans \(.applicationName)"],
                    shortTitle: "Score de forme", systemImageName: "heart.text.square")
        AppShortcut(intent: NightQuestionIntent(),
                    phrases: ["Comment était ma nuit dans \(.applicationName)",
                              "Ma nuit dans \(.applicationName)"],
                    shortTitle: "Dernière nuit", systemImageName: "moon.zzz.fill")
        AppShortcut(intent: WeightQuestionIntent(),
                    phrases: ["Où en est mon poids dans \(.applicationName)",
                              "Mon poids dans \(.applicationName)"],
                    shortTitle: "Poids", systemImageName: "figure")
        AppShortcut(intent: SyncNowIntent(),
                    phrases: ["Synchronise \(.applicationName) avec le Mac"],
                    shortTitle: "Synchroniser", systemImageName: "arrow.triangle.2.circlepath")
    }
}
