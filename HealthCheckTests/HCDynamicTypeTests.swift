import XCTest
@testable import HealthCheck

final class HCDynamicTypeTests: XCTestCase {
    func test_ringScale_followsTheTextSizeWithinItsBounds() {
        XCTAssertEqual(HCDynamicType.ringScale(1), 1)
        XCTAssertEqual(HCDynamicType.ringScale(1.2), 1.2, accuracy: 0.0001)
    }

    /// Aux tailles d'accessibilité, le facteur brut dépasse 2 : l'anneau
    /// s'arrête à 1,5 pour tenir dans la largeur d'un iPhone.
    func test_ringScale_isCappedAtAccessibilitySizes() {
        XCTAssertEqual(HCDynamicType.ringScale(2.6), 1.5)
        XCTAssertEqual(HCDynamicType.ringScale(0.6), 0.85)
    }

    func test_badgeScale_isCapped() {
        XCTAssertEqual(HCDynamicType.badgeScale(3), 1.6)
        XCTAssertEqual(HCDynamicType.badgeScale(1.1), 1.1, accuracy: 0.0001)
    }

    func test_nonFiniteFactor_fallsBackToOne() {
        XCTAssertEqual(HCDynamicType.ringScale(.nan), 1)
        XCTAssertEqual(HCDynamicType.ringScale(.infinity), 1)
    }
}
