import XCTest

/// Base des tests d'interface du compagnon.
///
/// La base de capture vient de l'environnement du lanceur de tests :
/// `TEST_RUNNER_HC_FIXTURE_DB=<chemin> xcodebuild test …` (xcodebuild retire
/// le préfixe `TEST_RUNNER_`). Elle est transmise à l'app à chaque lancement,
/// relance à froid comprise : c'est elle qui, en DEBUG, écarte la feuille
/// d'autorisation Santé. Sans elle, les tests sont sautés.
@MainActor
class CompanionUITestCase: XCTestCase {
    /// La base de 1,7 Go met ~35 s à charger ; la première copie dans un
    /// simulateur neuf ajoute la copie elle-même.
    let loadTimeout: TimeInterval = 120
    var app: XCUIApplication!
    /// Variables propres à un test, ajoutées à chaque lancement.
    var extraEnvironment: [String: String] = [:]

    override func setUp() async throws {
        continueAfterFailure = false
        guard fixtureEnvironment["HC_FIXTURE_DB"] != nil else {
            throw XCTSkip("TEST_RUNNER_HC_FIXTURE_DB absent : pas de base de capture.")
        }
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication()
    }

    override func tearDown() async throws {
        app?.terminate()
        XCUIDevice.shared.orientation = .portrait
    }

    var fixtureEnvironment: [String: String] {
        ProcessInfo.processInfo.environment.filter { $0.key.hasPrefix("HC_FIXTURE_") }
    }

    /// Lance l'app sur `section`, avec ou sans séance choisie (toujours
    /// explicites : la scène gardée par le test précédent ne doit pas décider
    /// de l'écran de départ). `nil` pour l'un et l'autre : la scène restaurée.
    func launch(section: String?, workout: Bool? = false) {
        var environment = fixtureEnvironment.merging(extraEnvironment) { $1 }
        if let section { environment["HC_FIXTURE_SECTION"] = section }
        if let workout { environment["HC_FIXTURE_WORKOUT"] = workout ? "route" : "none" }
        app.launchEnvironment = environment
        app.launch()
    }

    func rotate(_ orientation: UIDeviceOrientation) {
        XCUIDevice.shared.orientation = orientation
        // La rotation reconstruit la navigation ; on attend qu'elle se pose.
        _ = app.wait(for: .runningForeground, timeout: 5)
        Thread.sleep(forTimeInterval: 2)
    }

    func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func attachText(_ name: String, _ text: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - Repères

    var window: XCUIElement { app.windows.firstMatch }
    var tabBar: XCUIElement { app.tabBars.firstMatch }
    /// Le bouton de la barre latérale repliée (étiquette système, française
    /// parce que l'app est en `fr`).
    var showSidebarButton: XCUIElement { app.buttons["Afficher la barre latérale"] }

    /// La séance affichée, quelle que soit la navigation qui la montre.
    var workoutDetail: XCUIElement {
        app.scrollViews.matching(NSPredicate(format: "identifier BEGINSWITH 'workout.detail.'")).firstMatch
    }

    /// Le graphique d'une carte des Tendances. L'identifiant se propage aussi
    /// à l'enveloppe de la carte : on garde l'élément à la hauteur du tracé.
    func trendsChart(_ block: String) -> XCUIElement {
        let matches = app.otherElements.matching(identifier: "trends.chart.\(block)")
        for element in matches.allElementsBoundByIndex where element.frame.height < 200 {
            return element
        }
        return matches.firstMatch
    }

    /// Vrai quand l'élément est dessiné dans la fenêtre (et non hors champ
    /// dans une `ScrollView`).
    func isOnScreen(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        return !frame.isEmpty && window.frame.contains(CGPoint(x: frame.midX, y: frame.midY))
    }

    /// Fait défiler l'écran vers le haut jusqu'à amener l'élément dans le
    /// tiers haut de la fenêtre.
    func scrollUntilNearTop(_ element: XCUIElement, maxSwipes: Int = 12) {
        for _ in 0..<maxSwipes {
            if element.exists, isOnScreen(element), element.frame.minY < window.frame.height / 3 { return }
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
    }

    /// Ramène l'écran en haut : la scène garde le défilement du test
    /// précédent. `header` est un élément du haut de l'écran.
    func scrollToTop(showing header: XCUIElement) {
        for _ in 0..<8 where !(isOnScreen(header) && header.frame.minY < window.frame.height / 2) {
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
            let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0.1)
        }
        Thread.sleep(forTimeInterval: 1)
    }

    /// Où est la séance affichée : volet à côté de la liste, ou poussée.
    func layoutMeasures() -> String {
        let rows = app.buttons.matching(identifier: "workout.row").allElementsBoundByIndex
        return """
            window: \(window.frame)
            workout detail: \(workoutDetail.frame)
            back button: \(app.navigationBars.buttons["BackButton"].exists)
            sidebar visible: \(isOnScreen(app.navigationBars["HealthCheck"]))
            workout rows on screen: \(rows.filter { isOnScreen($0) }.count)
            """
    }

    func waitFor(_ element: XCUIElement, _ message: String, timeout: TimeInterval? = nil,
                 file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(element.waitForExistence(timeout: timeout ?? loadTimeout), message, file: file, line: line)
    }
}
