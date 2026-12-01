import XCTest
@testable import HealthCheckCompanion

/// Rotation ou pli : l'écran est reconstruit et revient au bloc gardé en
/// scène, traduit dans la nouvelle mise en page.
final class CompanionScrollMemoryTests: XCTestCase {
    func test_homeBlock_narrowRestoresEveryBlockToItself() {
        for block in HomeBlock.allCases {
            XCTAssertEqual(HomeBlock.restored(from: block.rawValue, wide: false), block)
        }
    }

    /// L'Accueil large n'a pas de bloc « Aujourd'hui » à lui seul : il vit
    /// dans la rangée de la forme du jour. Sans cette traduction, tourner le
    /// téléphone sur « Aujourd'hui » ramènerait en haut de l'écran.
    func test_homeBlock_todayResolvesToTheReadinessRowWhenWide() {
        XCTAssertEqual(HomeBlock.restored(from: HomeBlock.today.rawValue, wide: true), .readiness)
        for block in HomeBlock.allCases where block != .today {
            XCTAssertEqual(HomeBlock.restored(from: block.rawValue, wide: true), block)
        }
    }

    func test_restored_nothingStoredOrUnknownValueGivesNil() {
        XCTAssertNil(HomeBlock.restored(from: nil, wide: false))
        XCTAssertNil(HomeBlock.restored(from: "bloc-disparu", wide: true))
    }

    func test_scrollKeys_areDistinctPerSection() {
        let keys = Set(CompanionSection.allCases.map(CompanionSceneStorage.scroll))
        XCTAssertEqual(keys.count, CompanionSection.allCases.count)
        XCTAssertFalse(keys.contains(CompanionSceneStorage.section))
    }
}
