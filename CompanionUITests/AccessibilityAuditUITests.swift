import XCTest

/// Audit d'accessibilité de chaque écran principal, en relevé seulement :
/// jamais un échec. Les problèmes sont joints au résultat
/// (`a11y-audit-<écran>`) et recopiés dans
/// `docs/superpowers/a11y-baseline-2026-12.md`.
final class AccessibilityAuditUITests: CompanionUITestCase {
    func testAuditTodayScreens() {
        launch(section: "correlations")
        waitFor(app.navigationBars["Corrélations"], "Corrélations ne s'est pas ouvert.")
        Thread.sleep(forTimeInterval: 3)
        audit("correlations")

        app.navigationBars.buttons["BackButton"].tap()
        waitFor(app.navigationBars["Accueil"], "L'Accueil ne s'est pas ouvert.", timeout: 30)
        waitFor(app.staticTexts["Forme du jour"], "L'Accueil n'a pas chargé.")
        audit("home")

        for (tab, name, bar) in [("Activité", "activity", "Activité"), ("Sommeil", "sleep", "Sommeil"),
                                 ("Entraînement", "training", "Entraînement"), ("Corps", "body", "Corps")] {
            tabBar.buttons[tab].tap()
            waitFor(app.navigationBars[bar], "\(tab) ne s'est pas ouvert.", timeout: 30)
            Thread.sleep(forTimeInterval: 5)
            audit(name)
        }
    }

    func testAuditWorkouts() {
        launch(section: "workouts")
        waitFor(app.buttons.matching(identifier: "workout.row").firstMatch, "Séances n'a pas chargé.")
        audit("workouts")
    }

    func testAuditWorkoutDetail() {
        launch(section: "workouts", workout: true)
        waitFor(workoutDetail, "La séance ne s'est pas ouverte.")
        Thread.sleep(forTimeInterval: 3)
        audit("workout-detail")
    }

    func testAuditTrends() {
        launch(section: "trends")
        waitFor(trendsChart("restingHeartRate"), "Les Tendances n'ont pas chargé.")
        audit("trends")
    }

    private func audit(_ screen: String) {
        var lines: [String] = []
        do {
            try app.performAccessibilityAudit(for: .all) { issue in
                let element = issue.element
                lines.append([Self.name(of: issue.auditType), issue.compactDescription,
                              element.map { "\($0.elementType.rawValue)" } ?? "-",
                              element?.label ?? "", element?.identifier ?? ""].joined(separator: "\t"))
                return true // relevé : aucun problème ne fait échouer la suite
            }
        } catch {
            // Un audit qui n'aboutit pas (délai dépassé sur un écran chargé)
            // est lui aussi un relevé, pas un échec.
            lines.append("AUDIT-INCOMPLETE\t\(error.localizedDescription)")
        }
        attachText("a11y-audit-\(screen)", lines.joined(separator: "\n"))
        snapshot("a11y-\(screen)")
    }

    private static func name(of type: XCUIAccessibilityAuditType) -> String {
        let names: [(XCUIAccessibilityAuditType, String)] = [
            (.contrast, "contrast"), (.elementDetection, "elementDetection"), (.hitRegion, "hitRegion"),
            (.sufficientElementDescription, "sufficientElementDescription"), (.dynamicType, "dynamicType"),
            (.textClipped, "textClipped"), (.trait, "trait"),
        ]
        return names.filter { type.contains($0.0) }.map(\.1).joined(separator: "+")
    }
}
