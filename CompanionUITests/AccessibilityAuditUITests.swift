import XCTest

/// Audit d'accessibilité de chaque écran principal, en relevé seulement :
/// jamais un échec. Les problèmes sont joints au résultat
/// (`a11y-audit-<écran>`) et recopiés dans
/// `docs/superpowers/a11y-baseline-2026-12.md`.
final class AccessibilityAuditUITests: CompanionUITestCase {
    // Un test par écran : un audit qui n'aboutit pas (Corrélations) ne
    // prive plus les écrans suivants de leur relevé. Chaque écran est
    // attendu sur l'identifiant de son en-tête, jamais sur un texte qui
    // dépend de la date de la base de capture.

    func testAuditHome() {
        launch(section: "home")
        waitForScreen("home")
        // L'en-tête paraît avant le premier calcul : on attend sa fin.
        let computing = app.staticTexts["Calcul en cours…"]
        if computing.exists {
            XCTAssertTrue(computing.waitForNonExistence(timeout: loadTimeout), "L'Accueil n'a pas chargé.")
        }
        Thread.sleep(forTimeInterval: 3)
        audit("home")
    }

    func testAuditCorrelations() {
        launch(section: "correlations")
        waitForScreen("correlations")
        Thread.sleep(forTimeInterval: 3)
        audit("correlations")
    }

    func testAuditActivity() { auditTab("activity") }
    func testAuditSleep() { auditTab("sleep") }
    func testAuditTraining() { auditTab("training") }
    func testAuditBody() { auditTab("body") }

    private func auditTab(_ section: String) {
        launch(section: section)
        waitForScreen(section)
        Thread.sleep(forTimeInterval: 5)
        audit(section)
    }

    private func waitForScreen(_ section: String) {
        waitFor(app.descendants(matching: .any)["screen.header.\(section)"].firstMatch,
                "L'écran \(section) ne s'est pas ouvert.")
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
