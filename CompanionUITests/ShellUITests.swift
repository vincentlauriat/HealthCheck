import XCTest

/// La navigation choisie sur la largeur de la fenêtre, en paysage.
final class ShellUITests: CompanionUITestCase {
    /// iPhone 18 Pro en paysage (~874 pt) : barre latérale repliée, pas
    /// d'onglets, un vrai titre dans le détail.
    func testLandscapeLeftShowsCollapsedSidebar() throws {
        try checkCollapsedSidebar(.landscapeLeft, name: "landscapeLeft")
    }

    func testLandscapeRightShowsCollapsedSidebar() throws {
        try checkCollapsedSidebar(.landscapeRight, name: "landscapeRight")
    }

    private func checkCollapsedSidebar(_ orientation: UIDeviceOrientation, name: String) throws {
        XCUIDevice.shared.orientation = orientation
        launch(section: "trends")
        waitFor(trendsChart("restingHeartRate"), "Les Tendances n'ont pas chargé.")
        let width = window.frame.width
        try XCTSkipUnless(width >= 600 && width < 900,
                          "Fenêtre de \(width) pt : la barre latérale repliée vaut pour 600–899 pt.")
        scrollToTop(showing: app.staticTexts["Séries"])
        snapshot("pro-\(name)-trends")

        XCTAssertFalse(tabBar.exists, "Pas d'onglets sur un écran large.")
        XCTAssertTrue(showSidebarButton.exists, "Le bouton de la barre latérale manque : la vue scindée s'est repliée en pile.")
        XCTAssertTrue(app.navigationBars["Tendances"].exists, "Le détail n'a pas de titre.")
        XCTAssertTrue(isOnScreen(app.staticTexts["FC repos"]), "Le contenu du détail n'est pas affiché.")

        // La barre s'ouvre, mène à Séances et se referme sur le choix.
        showSidebarButton.tap()
        waitFor(app.navigationBars["HealthCheck"], "La barre latérale ne s'est pas ouverte.", timeout: 10)
        let workoutsRow = app.cells.containing(.staticText, identifier: "Séances").firstMatch
        Thread.sleep(forTimeInterval: 1.5) // fin de l'animation d'ouverture
        snapshot("pro-\(name)-sidebar-open")
        workoutsRow.tap()
        waitFor(app.navigationBars["Séances"], "Séances ne s'est pas ouvert depuis la barre latérale.", timeout: 30)
        XCTAssertTrue(showSidebarButton.waitForExistence(timeout: 5), "La barre latérale ne s'est pas refermée.")
        snapshot("pro-\(name)-workouts")
    }

    /// Séances lancée en paysage sur une séance : relevé de la mise en page
    /// (deux volets attendus sur un écran large), la séance doit être là.
    func testLandscapeLaunchOnWorkout() {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(section: "workouts", workout: true)
        waitFor(workoutDetail, "La séance n'est pas affichée.")
        Thread.sleep(forTimeInterval: 2)
        attachText("landscape-launch-workout-measures", layoutMeasures())
        snapshot("landscape-launch-workout")
    }

    /// Fenêtre de 900 pt et plus (iPhone 18 Pro Max en paysage, ~956 pt) :
    /// la barre latérale est ouverte d'emblée. On relève aussi la largeur du
    /// volet de détail de Séances, toujours mis en page étroit.
    func testWideLandscapeShowsSidebar() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        launch(section: "workouts", workout: true)
        waitFor(workoutDetail, "La séance n'a pas chargé.")
        let width = window.frame.width
        try XCTSkipUnless(width >= 900, "Fenêtre de \(width) pt : la barre latérale ouverte vaut pour 900 pt et plus.")
        snapshot("promax-landscape-workout")

        XCTAssertFalse(tabBar.exists, "Pas d'onglets sur un écran large.")
        XCTAssertTrue(app.navigationBars["HealthCheck"].exists && isOnScreen(app.navigationBars["HealthCheck"]),
                      "La barre latérale n'est pas ouverte d'emblée.")
        XCTAssertFalse(showSidebarButton.exists, "La barre latérale ne devrait pas être repliée.")
        attachText("promax-measures", layoutMeasures())
    }
}
