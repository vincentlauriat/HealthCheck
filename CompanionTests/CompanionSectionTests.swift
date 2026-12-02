import XCTest
@testable import HealthCheckCompanion

/// La navigation change de forme quand on plie ou déplie le téléphone :
/// onglets d'un côté, barre latérale de l'autre. Ces tests gardent la
/// correspondance entre les deux, qui est ce qui empêche de « perdre sa
/// place » en pliant.
final class CompanionSectionTests: XCTestCase {
    func test_tabs_areTheFiveNarrowScreenTabsInOrder() {
        XCTAssertEqual(CompanionSection.tabs, [.home, .activity, .sleep, .training, .body])
    }

    /// Chaque section de la barre latérale doit retomber sur un onglet qui
    /// existe : sinon replier le téléphone afficherait un onglet vide.
    func test_everySection_foldsIntoAnExistingTab() {
        for section in CompanionSection.allCases {
            XCTAssertTrue(CompanionSection.tabs.contains(section.tab), "\(section) → \(section.tab)")
        }
    }

    func test_subScreens_foldIntoTheTabThatLeadsToThem() {
        XCTAssertEqual(CompanionSection.workouts.tab, .training)
        XCTAssertEqual(CompanionSection.trends.tab, .home)
        XCTAssertEqual(CompanionSection.correlations.tab, .home)
    }

    func test_tabs_foldIntoThemselves() {
        for tab in CompanionSection.tabs {
            XCTAssertEqual(tab.tab, tab)
        }
    }

    /// La section est gardée en `SceneStorage` par sa valeur brute.
    func test_rawValue_roundTrips() {
        for section in CompanionSection.allCases {
            XCTAssertEqual(CompanionSection(rawValue: section.rawValue), section)
        }
    }

    /// Plier, déplier ou tourner le téléphone reconstruit la navigation à
    /// partir de la section gardée : elle doit se retrouver elle-même, et
    /// s'afficher dans son onglet sous des onglets, telle quelle dans la
    /// barre latérale.
    func test_layoutTransition_keepsSectionAndSelection() {
        for section in CompanionSection.allCases {
            let restored = CompanionSection.restored(from: section.rawValue)
            XCTAssertEqual(restored, section)
            XCTAssertEqual(restored.selection(in: .tabs), section.tab, "\(section)")
            XCTAssertEqual(restored.selection(in: .sidebar(visibleByDefault: false)), section, "\(section)")
            XCTAssertEqual(restored.selection(in: .sidebar(visibleByDefault: true)), section, "\(section)")
        }
        XCTAssertEqual(CompanionSection.restored(from: "inconnue"), .home)
    }

    // MARK: - Pile de l'onglet Entraînement

    /// Replier le téléphone sur une séance ouverte en grand : sous des
    /// onglets, Entraînement › Séances › la séance, pas la racine de l'onglet.
    func test_trainingPath_foldedOnASelectedWorkoutPushesSeancesThenTheWorkout() {
        XCTAssertEqual(CompanionNavigation.trainingPath(section: .workouts, workout: 42),
                       [.workouts, .workout(42)])
    }

    func test_trainingPath_foldedOnSeancesWithoutSelectionPushesSeancesOnly() {
        XCTAssertEqual(CompanionNavigation.trainingPath(section: .workouts, workout: nil), [.workouts])
    }

    /// Une séance choisie ne pousse rien hors de la section Séances.
    func test_trainingPath_otherSectionsPushNothing() {
        XCTAssertEqual(CompanionNavigation.trainingPath(section: .training, workout: 42), [])
        XCTAssertEqual(CompanionNavigation.trainingPath(section: .home, workout: nil), [])
    }

    /// Revenir en arrière défait la sélection : la séance d'abord, puis
    /// Séances — et un dépli montre alors la vue d'ensemble, pas la séance.
    func test_trainingPathState_poppingClearsSelectionThenSection() {
        let full = CompanionNavigation.state(after: [.workouts, .workout(42)], current: .workouts, workout: nil)
        XCTAssertEqual(full.section, .workouts)
        XCTAssertEqual(full.workout, 42)

        let seances = CompanionNavigation.state(after: [.workouts], current: .workouts, workout: 42)
        XCTAssertEqual(seances.section, .workouts)
        XCTAssertNil(seances.workout)

        let root = CompanionNavigation.state(after: [], current: .workouts, workout: nil)
        XCTAssertEqual(root.section, .training)
        XCTAssertNil(root.workout)
    }

    /// La pile vide de l'onglet Entraînement, écrite pendant que l'Accueil
    /// est ouvert, ne ramène pas la scène à Entraînement et n'oublie pas la
    /// séance choisie.
    func test_trainingPathState_writeWhileAnotherTabIsOpenKeepsSectionAndWorkout() {
        let state = CompanionNavigation.state(after: [], current: .home, workout: 42)
        XCTAssertEqual(state.section, .home)
        XCTAssertEqual(state.workout, 42)

        let trends = CompanionNavigation.state(after: [], current: .trends, workout: nil)
        XCTAssertEqual(trends.section, .trends)
        XCTAssertNil(trends.workout)
    }

    func test_trainingPath_roundTripsThroughState() {
        for path: [CompanionRoute] in [[], [.workouts], [.workouts, .workout(7)]] {
            let state = CompanionNavigation.state(after: path, current: .training, workout: nil)
            XCTAssertEqual(CompanionNavigation.trainingPath(section: state.section, workout: state.workout), path)
        }
    }

    // MARK: - Mémoire des onglets

    /// Quitter Entraînement › Séances pour l'Accueil puis revenir retrouve
    /// Séances, pas la racine de l'onglet.
    func test_selectingATab_restoresTheSectionLeftThere() {
        let remembered: [CompanionSection: CompanionSection] = [.training: .workouts, .home: .home]
        XCTAssertEqual(CompanionNavigation.section(afterSelecting: .training, current: .home,
                                                   remembered: remembered), .workouts)
    }

    /// Toucher l'onglet déjà ouvert revient à sa racine.
    func test_reselectingTheCurrentTab_returnsToItsRoot() {
        let remembered: [CompanionSection: CompanionSection] = [.training: .workouts]
        XCTAssertEqual(CompanionNavigation.section(afterSelecting: .training, current: .workouts,
                                                   remembered: remembered), .training)
    }

    func test_selectingATab_withNothingRememberedOpensItsRoot() {
        XCTAssertEqual(CompanionNavigation.section(afterSelecting: .sleep, current: .home, remembered: [:]), .sleep)
    }

    /// Une valeur qui n'appartient pas à l'onglet n'y est jamais ouverte.
    func test_selectingATab_ignoresASectionOfAnotherTab() {
        XCTAssertEqual(CompanionNavigation.section(afterSelecting: .training, current: .home,
                                                   remembered: [.training: .trends]), .training)
    }

    func test_remembering_keepsTheLastSectionPerTab() {
        var remembered: [CompanionSection: CompanionSection] = [:]
        remembered = CompanionNavigation.remembering(.workouts, in: remembered)
        remembered = CompanionNavigation.remembering(.trends, in: remembered)
        XCTAssertEqual(remembered[.training], .workouts)
        XCTAssertEqual(remembered[.home], .trends)
        remembered = CompanionNavigation.remembering(.training, in: remembered)
        XCTAssertEqual(remembered[.training], .training)
    }

    /// « Voir mes séances » ouvre la liste : une séance choisie plus tôt
    /// n'est pas poussée par-dessus.
    func test_workoutsLink_opensTheListWithoutAStaleSelection() {
        // Une séance choisie plus tôt serait poussée par-dessus la liste…
        XCTAssertEqual(CompanionNavigation.trainingPath(section: .workouts, workout: 42), [.workouts, .workout(42)])
        // … le lien remplace donc la sélection gardée au lieu de la reprendre.
        let state = CompanionNavigation.openingWorkoutsList()
        XCTAssertEqual(state.section, .workouts)
        XCTAssertNil(state.workout)
        XCTAssertEqual(CompanionNavigation.trainingPath(section: state.section, workout: state.workout), [.workouts])
    }

    /// Revenir de la séance à la liste (pile `[.workouts]`) défait la
    /// sélection.
    func test_trainingPathState_poppingToSeancesClearsTheSelection() {
        let state = CompanionNavigation.state(after: [.workouts], current: .workouts, workout: 42)
        XCTAssertEqual(state.section, .workouts)
        XCTAssertNil(state.workout)
        XCTAssertEqual(CompanionNavigation.trainingPath(section: state.section, workout: state.workout), [.workouts])
    }

    // MARK: - Accueil › Tendances, Corrélations

    /// Replier le téléphone sur Tendances (ou y revenir par l'onglet) la
    /// retrouve poussée sous l'Accueil, pas la racine de l'onglet.
    func test_homePath_trendsAndCorrelationsArePushedUnderAccueil() {
        XCTAssertEqual(CompanionNavigation.homePath(section: .trends), [.trends])
        XCTAssertEqual(CompanionNavigation.homePath(section: .correlations), [.correlations])
    }

    func test_homePath_otherSectionsPushNothing() {
        for section in CompanionSection.allCases where section != .trends && section != .correlations {
            XCTAssertEqual(CompanionNavigation.homePath(section: section), [], section.rawValue)
        }
    }

    /// Revenir de Tendances ramène à l'Accueil, pas à Entraînement.
    func test_homeSection_poppingReturnsToAccueil() {
        XCTAssertEqual(CompanionNavigation.homeSection(after: [], current: .trends), .home)
    }

    /// La pile vide de l'Accueil, écrite pendant que Corps est ouvert, ne
    /// ramène pas à l'Accueil.
    func test_homeSection_writeWhileAnotherTabIsOpenKeepsTheSection() {
        XCTAssertEqual(CompanionNavigation.homeSection(after: [], current: .body), .body)
        XCTAssertEqual(CompanionNavigation.homeSection(after: [], current: .workouts), .workouts)
    }

    func test_homePath_roundTripsThroughSection() {
        for section in [CompanionSection.home, .trends, .correlations] {
            XCTAssertEqual(CompanionNavigation.homeSection(after: CompanionNavigation.homePath(section: section), current: section), section)
        }
    }

    /// Quitter Accueil › Tendances pour Corps puis revenir rouvre Tendances.
    func test_selectingAccueil_reopensTheTrendsLeftThere() {
        var remembered = CompanionNavigation.remembering(.trends, in: [:])
        remembered = CompanionNavigation.remembering(.body, in: remembered)
        let section = CompanionNavigation.section(afterSelecting: .home, current: .body, remembered: remembered)
        XCTAssertEqual(section, .trends)
        XCTAssertEqual(CompanionNavigation.homePath(section: section), [.trends])
    }

    // MARK: - Liens des widgets

    func test_deepLink_roundTripsEverySection() {
        for section in CompanionSection.allCases {
            XCTAssertEqual(CompanionSection(deepLink: CompanionSection.deepLink(section)), section)
        }
        XCTAssertEqual(CompanionSection.deepLink(.sleep).absoluteString, "healthcheck://section/sleep")
    }

    func test_deepLink_rejectsOtherSchemesAndUnknownSections() {
        XCTAssertNil(CompanionSection(deepLink: URL(string: "https://section/sleep")!))
        XCTAssertNil(CompanionSection(deepLink: URL(string: "healthcheck://section/nope")!))
        XCTAssertNil(CompanionSection(deepLink: URL(string: "healthcheck://other/sleep")!))
    }
}
