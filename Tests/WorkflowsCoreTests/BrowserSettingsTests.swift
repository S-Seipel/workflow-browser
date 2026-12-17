import Foundation
import XCTest
@testable import WorkflowsCore

final class BrowserSettingsTests: XCTestCase {
    private var legacySettings: [String: Any] {
        [
            "retainedTabCount": 7,
            "blockingEnabled": false,
            "allowedHosts": ["example.com", "localhost"],
            "inspectorEnabled": false
        ]
    }

    func testLegacySettingsPreservePreferencesAndEnableGoogleDarkByDefault() throws {
        let data = try JSONSerialization.data(withJSONObject: legacySettings)
        let settings = try JSONDecoder().decode(BrowserSettings.self, from: data)

        XCTAssertEqual(settings.retainedTabCount, 7)
        XCTAssertFalse(settings.blockingEnabled)
        XCTAssertEqual(settings.allowedHosts, ["example.com", "localhost"])
        XCTAssertFalse(settings.inspectorEnabled)
        XCTAssertTrue(settings.googleSearchDarkEnabled)
    }

    func testDisabledGoogleDarkSurvivesEncodingAndDecoding() throws {
        let settings = BrowserSettings(
            retainedTabCount: 7,
            blockingEnabled: false,
            allowedHosts: ["example.com", "localhost"],
            inspectorEnabled: false,
            googleSearchDarkEnabled: false
        )
        let data = try JSONEncoder().encode(settings)
        let restored = try JSONDecoder().decode(BrowserSettings.self, from: data)

        XCTAssertFalse(restored.googleSearchDarkEnabled)
        XCTAssertEqual(restored, settings)
    }

    func testInvalidGoogleDarkValuesAreRejectedInsteadOfUsingDefault() throws {
        let invalidValues: [Any] = ["false", 1, NSNull()]
        for invalidValue in invalidValues {
            var document = legacySettings
            document["googleSearchDarkEnabled"] = invalidValue
            let data = try JSONSerialization.data(withJSONObject: document)

            XCTAssertThrowsError(try JSONDecoder().decode(BrowserSettings.self, from: data)) { error in
                XCTAssertTrue(error is DecodingError)
            }
        }
    }

    func testMissingOriginalSettingsKeysRemainInvalid() throws {
        let requiredKeys = ["retainedTabCount", "blockingEnabled", "allowedHosts", "inspectorEnabled"]
        for missingKey in requiredKeys {
            var document = legacySettings
            document["googleSearchDarkEnabled"] = false
            document.removeValue(forKey: missingKey)
            let data = try JSONSerialization.data(withJSONObject: document)

            XCTAssertThrowsError(try JSONDecoder().decode(BrowserSettings.self, from: data)) { error in
                guard case let DecodingError.keyNotFound(key, _) = error else {
                    return XCTFail("Expected missing-key error for \(missingKey), received \(error)")
                }
                XCTAssertEqual(key.stringValue, missingKey)
            }
        }
    }
}
