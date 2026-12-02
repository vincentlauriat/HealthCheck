import XCTest

/// L'écran d'accueil du premier lancement, forcé par `HC_FIXTURE_ONBOARDING`
/// (la base de capture l'écarte sinon). Sous la base de capture,
/// « Continuer » ne demande rien à HealthKit : aucune feuille système ne
/// vient masquer l'Accueil.
final class OnboardingUITests: CompanionUITestCase {
    func testOnboardingExplainsThenContinuesToHome() {
        extraEnvironment = ["HC_FIXTURE_ONBOARDING": "1"]
        launch(section: "home")

        let continueButton = app.buttons["onboarding.continue"]
        waitFor(continueButton, "l'écran d'accueil doit s'afficher au lancement")
        XCTAssertTrue(app.staticTexts["Bienvenue dans HealthCheck"].exists)
        snapshot("onboarding")

        continueButton.tap()
        waitFor(app.descendants(matching: .any)["screen.header.home"].firstMatch, "« Continuer » doit mener à l'Accueil")
        XCTAssertFalse(continueButton.exists)
    }
}

