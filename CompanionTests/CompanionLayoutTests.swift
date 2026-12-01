import XCTest
@testable import HealthCheckCompanion

/// La navigation et les écrans se décident sur la largeur mesurée, jamais
/// sur le modèle d'appareil. Ces tests gardent les deux seuils (600 et 900
/// points) et ce qu'ils donnent sur les largeurs réelles des appareils.
final class CompanionLayoutTests: XCTestCase {
    func test_isWide_boundaryAt600() {
        XCTAssertFalse(CompanionLayout.isWide(width: 599.5))
        XCTAssertTrue(CompanionLayout.isWide(width: 600))
    }

    /// iPhone en portrait, écran extérieur du Duo.
    func test_shell_tabsBelow600() {
        for width: CGFloat in [320, 390, 440, 599.5] {
            XCTAssertEqual(CompanionLayout.shell(width: width), .tabs, "\(width)")
        }
    }

    /// Duo déplié en portrait (669), iPhone en paysage (874) : la barre
    /// latérale existe mais reste repliée pour laisser la largeur au détail.
    func test_shell_sidebarHiddenFrom600To899() {
        for width: CGFloat in [600, 669, 874, 899.5] {
            XCTAssertEqual(CompanionLayout.shell(width: width), .sidebar(visibleByDefault: false), "\(width)")
        }
    }

    /// Duo déplié en paysage (951), iPad (1366) : barre latérale ouverte.
    func test_shell_sidebarVisibleFrom900() {
        for width: CGFloat in [900, 951, 1366] {
            XCTAssertEqual(CompanionLayout.shell(width: width), .sidebar(visibleByDefault: true), "\(width)")
        }
    }

    /// Le détail à côté d'une barre de ~320 points sur le Duo en paysage doit
    /// rester assez large pour les mises en page à deux colonnes.
    func test_detailBesideSidebarOnDuoLandscapeIsWide() {
        XCTAssertTrue(CompanionLayout.isWide(width: 951 - 320))
    }

    // MARK: - Fraîcheur de l'envoi au Mac

    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    func test_syncStatus_text() {
        XCTAssertEqual(CompanionSyncStatus.unpaired.text(relativeTo: now), "Non appairé")
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: nil).text(relativeTo: now),
                       "Mac · jamais synchronisé")
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: now.addingTimeInterval(-2 * 3600)).text(relativeTo: now),
                       "Mac · il y a 2 heures")
    }

    func test_syncStatus_state() {
        XCTAssertEqual(CompanionSyncStatus.unpaired.state(relativeTo: now), .neutral)
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: nil).state(relativeTo: now), .caution)
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: now.addingTimeInterval(-35 * 3600)).state(relativeTo: now), .good)
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: now.addingTimeInterval(-37 * 3600)).state(relativeTo: now), .caution)
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: now.addingTimeInterval(-3.9 * 86_400)).state(relativeTo: now), .caution)
        XCTAssertEqual(CompanionSyncStatus.paired(lastSync: now.addingTimeInterval(-4.1 * 86_400)).state(relativeTo: now), .alert)
    }

    // MARK: - Rotation

    /// L'app tourne librement : portrait et les deux paysages, sur tout iPhone.
    func test_supportedOrientations_includePortraitAndBothLandscapes() {
        let orientations = Bundle.main.infoDictionary?["UISupportedInterfaceOrientations"] as? [String] ?? []
        XCTAssertEqual(Set(orientations), ["UIInterfaceOrientationPortrait",
                                           "UIInterfaceOrientationLandscapeLeft",
                                           "UIInterfaceOrientationLandscapeRight"])
    }
}
