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
}
