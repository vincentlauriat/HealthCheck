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

    private func hex(_ value: UInt32) -> (CGFloat, CGFloat, CGFloat) {
        (CGFloat((value >> 16) & 0xFF) / 255, CGFloat((value >> 8) & 0xFF) / 255, CGFloat(value & 0xFF) / 255)
    }

    func test_stateColours_resolveDistinctLightAndDarkVariants() {
        let expected: [(String, Color, UInt32, UInt32)] = [
            ("good", HCColor.good, 0x1A6E43, 0x5CC785),
            ("caution", HCColor.caution, 0x925300, 0xFAB34D),
            ("alert", HCColor.alert, 0xB5262B, 0xF87878),
        ]
        for (name, color, light, dark) in expected {
            assertRGB(rgb(color, .light), hex(light), "\(name) light")
            assertRGB(rgb(color, .dark), hex(dark), "\(name) dark")
        }
    }

    func test_sideColumnWidth_is260OnIOS() {
        XCTAssertEqual(HCLayout.sideColumnWidth, 260)
    }
}
