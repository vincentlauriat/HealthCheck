import SwiftUI
import UIKit
import XCTest
@testable import HealthCheckCompanion

final class DesignSystemIOSTests: XCTestCase {
    private func rgb(_ color: Color, _ style: UIUserInterfaceStyle) -> (CGFloat, CGFloat, CGFloat) {
        let resolved = UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (r, g, b)
    }

    private func assertRGB(_ actual: (CGFloat, CGFloat, CGFloat), _ expected: (CGFloat, CGFloat, CGFloat),
                           _ label: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(actual.0, expected.0, accuracy: 0.01, "\(label) red", file: file, line: line)
        XCTAssertEqual(actual.1, expected.1, accuracy: 0.01, "\(label) green", file: file, line: line)
        XCTAssertEqual(actual.2, expected.2, accuracy: 0.01, "\(label) blue", file: file, line: line)
    }

    func test_stateColours_resolveDistinctLightAndDarkVariants() {
        let expected: [(String, Color, (CGFloat, CGFloat, CGFloat), (CGFloat, CGFloat, CGFloat))] = [
            ("good", HCColor.good, (0.16, 0.60, 0.38), (0.36, 0.78, 0.52)),
            ("caution", HCColor.caution, (0.88, 0.54, 0.08), (0.98, 0.70, 0.30)),
            ("alert", HCColor.alert, (0.82, 0.24, 0.26), (0.96, 0.44, 0.44)),
        ]
        for (name, color, light, dark) in expected {
            assertRGB(rgb(color, .light), light, "\(name) light")
            assertRGB(rgb(color, .dark), dark, "\(name) dark")
        }
    }

    func test_sideColumnWidth_is260OnIOS() {
        XCTAssertEqual(HCLayout.sideColumnWidth, 260)
    }
}
