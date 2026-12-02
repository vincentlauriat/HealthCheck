import XCTest
@testable import HealthCheckCompanion

/// Le manifeste de confidentialité est bien embarqué dans l'app, et déclare
/// ce que le code utilise : `UserDefaults` pour l'usage de l'app elle-même
/// (CA92.1), aucun pistage, aucune donnée collectée.
final class PrivacyManifestIOSTests: XCTestCase {
    private func manifest() throws -> [String: Any] {
        let url = try XCTUnwrap(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"),
                                "PrivacyInfo.xcprivacy absent du paquet de l'app")
        let data = try Data(contentsOf: url)
        return try XCTUnwrap(PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])
    }

    func test_manifest_isBundled_andDeclaresNoTracking() throws {
        let plist = try manifest()
        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((plist["NSPrivacyTrackingDomains"] as? [String])?.count, 0)
        XCTAssertEqual((plist["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
    }

    func test_manifest_declaresUserDefaultsForTheAppsOwnUse() throws {
        let apis = try XCTUnwrap(try manifest()["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let userDefaults = apis.first { ($0["NSPrivacyAccessedAPIType"] as? String) == "NSPrivacyAccessedAPICategoryUserDefaults" }
        XCTAssertEqual(userDefaults?["NSPrivacyAccessedAPITypeReasons"] as? [String], ["CA92.1"])
    }
}
