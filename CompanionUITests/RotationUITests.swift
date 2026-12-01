import XCTest

/// Tourner le téléphone change la navigation, pas l'endroit où l'on est.
final class RotationUITests: CompanionUITestCase {
    func testRotationKeepsSelectedWorkout() {
        launch(section: "workouts", workout: true)
        waitFor(workoutDetail, "La séance n'a pas été poussée.")
        let shown = workoutDetail.identifier
        snapshot("rotation-workout-portrait")

        rotate(.landscapeLeft)
        let landscape = app.scrollViews[shown]
        waitFor(landscape, "Après rotation, la séance \(shown) n'est plus affichée.", timeout: 20)
        attachText("rotation-workout-landscape-measures", layoutMeasures())
        snapshot("rotation-workout-landscape")
        // Barre latérale repliée (600–899 pt) : le détail a toute la
        // largeur, donc deux volets — la séance à côté de la liste, comme
        // lancée directement en paysage, et non poussée par-dessus.
        let width = window.frame.width
        if width >= 600 && width < 900 {
            assertWorkoutBesideList("Juste après la rotation")
            // L'état relevé juste après la rotation est-il stable ?
            Thread.sleep(forTimeInterval: 5)
            attachText("rotation-workout-landscape-measures-5s", layoutMeasures())
            assertWorkoutBesideList("5 s après la rotation")
        }

        rotate(.portrait)
        waitFor(app.scrollViews[shown], "Revenu en portrait, la séance \(shown) n'est plus affichée.", timeout: 20)
        XCTAssertTrue(tabBar.exists)
        snapshot("rotation-workout-portrait-again")
    }

    private func assertWorkoutBesideList(_ moment: String, file: StaticString = #filePath, line: UInt = #line) {
        let rows = app.buttons.matching(identifier: "workout.row").allElementsBoundByIndex
        XCTAssertFalse(app.navigationBars.buttons["BackButton"].exists,
                       "\(moment) : la séance est poussée (bouton retour) au lieu d'être à côté de la liste.",
                       file: file, line: line)
        XCTAssertFalse(rows.filter { isOnScreen($0) }.isEmpty,
                       "\(moment) : aucune ligne de la liste n'est affichée à côté de la séance.",
                       file: file, line: line)
        XCTAssertGreaterThan(workoutDetail.frame.minX, 0,
                             "\(moment) : la séance occupe toute la largeur.", file: file, line: line)
    }

    /// Les deux mises en page n'ordonnent pas les blocs pareil (en large,
    /// les observations passent avant la semaine) : on vérifie qu'on reste
    /// sur un bloc du bas, pas sur un pixel. Un retour en haut échoue.
    func testRotationKeepsHomeScrollPosition() {
        launch(section: "home")
        let readiness = app.staticTexts["Forme du jour"]
        waitFor(readiness, "L'Accueil n'a pas chargé.")
        let observations = app.staticTexts["Observations"]
        scrollUntilNearTop(observations)
        XCTAssertTrue(isOnScreen(observations), "Le défilement n'a pas atteint les observations.")
        XCTAssertFalse(isOnScreen(readiness), "La forme du jour devrait être hors champ.")
        Thread.sleep(forTimeInterval: 1)
        snapshot("rotation-home-portrait")

        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            rotate(orientation)
            let name = orientation == .portrait ? "portrait-again" : "landscape"
            let lower = ["Cette semaine", "Observations", "VO₂max"].filter { isOnScreen(app.staticTexts[$0]) }
            attachText("rotation-home-\(name)-blocks", "on screen: \(lower)")
            snapshot("rotation-home-\(name)")
            XCTAssertFalse(isOnScreen(readiness), "Après rotation (\(name)), l'Accueil est revenu en haut.")
            XCTAssertFalse(lower.isEmpty, "Après rotation (\(name)), aucun bloc du bas n'est affiché.")
        }
    }

    func testRotationKeepsTrendsPeriod() {
        launch(section: "trends")
        waitFor(trendsChart("restingHeartRate"), "Les Tendances n'ont pas chargé.")
        scrollToTop(showing: app.staticTexts["Séries"])
        app.segmentedControls.buttons["6 mois"].tap()
        let sixMonths = app.staticTexts["FC repos, poids, VO₂ max et sommeil sur les 6 derniers mois."]
        waitFor(sixMonths, "La période n'a pas changé.", timeout: 20)

        for orientation in [UIDeviceOrientation.landscapeLeft, .portrait] {
            rotate(orientation)
            XCTAssertTrue(app.segmentedControls.buttons["6 mois"].isSelected,
                          "Après rotation, le sélecteur n'est plus sur 6 mois.")
            XCTAssertTrue(sixMonths.exists, "Après rotation, les séries ne sont plus sur 6 mois.")
            snapshot("rotation-trends-\(orientation == .portrait ? "portrait" : "landscape")")
        }
    }
}
