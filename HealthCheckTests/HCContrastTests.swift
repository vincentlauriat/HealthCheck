import XCTest
@testable import HealthCheck

/// La formule WCAG elle-même : si elle se trompe, tous les tests de jetons
/// de contraste mentent avec elle.
final class HCContrastTests: XCTestCase {
    private typealias RGBA = HCContrast.RGBA

    func test_blackOnWhite_is21() {
        XCTAssertEqual(HCContrast.ratio(RGBA(hex: 0x000000), on: RGBA(hex: 0xFFFFFF)), 21, accuracy: 0.001)
    }

    func test_ratio_isSymmetric() {
        let a = RGBA(hex: 0x2A6FDB), b = RGBA(hex: 0xF2F2F7)
        XCTAssertEqual(HCContrast.ratio(a, on: b), HCContrast.ratio(b, on: a), accuracy: 0.0001)
    }

    /// Valeurs de référence connues : #767676 est le gris le plus clair qui
    /// passe 4,5:1 sur blanc, #777777 le premier qui échoue.
    func test_referenceGreys_straddleTheTextThreshold() {
        let white = RGBA(hex: 0xFFFFFF)
        XCTAssertEqual(HCContrast.ratio(RGBA(hex: 0x767676), on: white), 4.54, accuracy: 0.01)
        XCTAssertEqual(HCContrast.ratio(RGBA(hex: 0x777777), on: white), 4.48, accuracy: 0.01)
    }

    /// Une couleur semi-transparente se mesure une fois posée sur son fond :
    /// le gris secondaire d'iOS (#3C3C43 à 60 %) ne vaut pas 10,9:1 sur
    /// blanc mais 3,4:1.
    func test_translucentForeground_isCompositedOverTheBackground() {
        let secondaryLabel = RGBA(hex: 0x3C3C43, alpha: 0.6)
        XCTAssertEqual(HCContrast.ratio(secondaryLabel, on: RGBA(hex: 0xFFFFFF)), 3.44, accuracy: 0.02)
    }

    func test_composite_blendsLinearlyInSRGB() {
        let mixed = HCContrast.composite(RGBA(red: 1, green: 0, blue: 0, alpha: 0.25),
                                         over: RGBA(red: 0, green: 0, blue: 1))
        XCTAssertEqual(mixed.red, 0.25, accuracy: 0.0001)
        XCTAssertEqual(mixed.green, 0, accuracy: 0.0001)
        XCTAssertEqual(mixed.blue, 0.75, accuracy: 0.0001)
        XCTAssertEqual(mixed.alpha, 1)
    }
}
