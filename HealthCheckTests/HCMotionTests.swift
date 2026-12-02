import SwiftUI
import XCTest
@testable import HealthCheck

final class HCMotionTests: XCTestCase {
    func test_reduceMotion_dropsTheAnimation() {
        XCTAssertNil(HCMotion.animation(.easeOut(duration: 0.8), reduceMotion: true))
    }

    func test_withoutReduceMotion_keepsTheAnimation() {
        XCTAssertEqual(HCMotion.animation(.snappy, reduceMotion: false), .snappy)
    }

    func test_ringProgress_jumpsToTheValue_underReduceMotion() {
        XCTAssertEqual(HCMotion.ringProgress(target: 0.6, animated: 0, isStatic: false, reduceMotion: true), 0.6)
        XCTAssertEqual(HCMotion.ringProgress(target: 0.6, animated: 0, isStatic: true, reduceMotion: false), 0.6)
        XCTAssertEqual(HCMotion.ringProgress(target: 0.6, animated: 0.2, isStatic: false, reduceMotion: false), 0.2)
    }
}
