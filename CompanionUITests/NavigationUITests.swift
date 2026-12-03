import XCTest

/// Mémoire des onglets, relance à froid et réglages.
final class NavigationUITests: CompanionUITestCase {
    func testTabRemembersPushedSection() {
        launch(section: "workouts")
        waitFor(app.navigationBars["Séances"], "Séances n'est pas poussée sous Entraînement.")
        XCTAssertTrue(tabBar.buttons["Entraînement"].isSelected)

        tabBar.buttons["Accueil"].tap()
        waitFor(app.navigationBars["Accueil"], "L'Accueil ne s'est pas ouvert.", timeout: 10)
        tabBar.buttons["Entraînement"].tap()
        waitFor(app.navigationBars["Séances"], "Revenir à l'onglet n'a pas rouvert Séances.", timeout: 10)
        snapshot("tabs-back-on-workouts")

        tabBar.buttons["Entraînement"].tap()
        waitFor(app.navigationBars["Entraînement"], "Toucher l'onglet ouvert ne revient pas à sa racine.", timeout: 10)
        XCTAssertFalse(app.navigationBars["Séances"].exists)
        snapshot("tabs-training-root")
    }

    /// La scène est enregistrée en arrière-plan puis restaurée à la relance.
    func testColdLaunchRestoresWorkout() {
        launch(section: "workouts", workout: true)
        waitFor(workoutDetail, "La séance n'a pas été poussée.")
        let shown = workoutDetail.identifier

        XCUIDevice.shared.press(.home)
        Thread.sleep(forTimeInterval: 3)
        app.terminate()

        launch(section: nil, workout: nil) // ni section ni séance imposées
        waitFor(app.scrollViews[shown], "La relance n'a pas restauré la séance \(shown).")
        XCTAssertTrue(app.navigationBars.buttons["BackButton"].exists)
        snapshot("cold-launch-restored-workout")
    }

    func testSettingsSheetOpens() {
        launch(section: "home")
        waitFor(app.staticTexts["Forme du jour"], "L'Accueil n'a pas chargé.")
        app.navigationBars["Accueil"].buttons["Réglages"].tap()
        waitFor(app.navigationBars["Réglages"], "La feuille des réglages ne s'est pas ouverte.", timeout: 10)
        XCTAssertTrue(app.buttons["Fermer"].exists)
        snapshot("settings-sheet")
        app.buttons["Fermer"].tap()
        XCTAssertTrue(app.navigationBars["Accueil"].waitForExistence(timeout: 10))
    }

    /// Un widget touché ouvre sa section, même réglages ouverts.
    func testWidgetLinkOpensItsSection() {
        launch(section: "home")
        waitFor(app.staticTexts["Forme du jour"], "L'Accueil n'a pas chargé.")
        app.navigationBars["Accueil"].buttons["Réglages"].tap()
        waitFor(app.navigationBars["Réglages"], "La feuille des réglages ne s'est pas ouverte.", timeout: 10)

        app.open(URL(string: "healthcheck://section/body")!)
        waitFor(app.descendants(matching: .any)["screen.header.body"].firstMatch,
                "Le lien du widget n'a pas ouvert Corps.", timeout: 15)
        XCTAssertTrue(tabBar.buttons["Corps"].isSelected)
        XCTAssertFalse(app.navigationBars["Réglages"].exists)
        snapshot("widget-link-body")
    }
}
